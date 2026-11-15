module Studio
  module PlanStats
    # Builds (or rebuilds) the cached anonymous aggregates of a creator plan for one day. Only people who allowed
    # sharing are counted. K-anonymity is enforced HERE: with fewer than K active people the row is stored with
    # enough_data = false and no numbers at all. Weight change is a distribution (median, quartiles, buckets), never
    # a per-person value, and only when at least K people have two weigh-ins; recipe lists only show recipes that
    # at least K people swapped / rated. Returns the CreatorPlanStat.
    class Build
      K = 5
      K_WEIGHT = 10 # body data needs a bigger crowd
      WINDOW = 7
      DROP_AFTER = 14

      def self.call(...) = new(...).call

      def initialize(plan:, day: Date.current)
        @plan = plan
        @day = day
      end

      def call
        starts = CreatorPlanFollowing.joins(:user).where(creator_plan: @plan, share_stats: true)
                                     .where.not(user_id: @plan.author_id).where(users: { role: "user" }).pluck(:user_id, :started_on).to_h
        entries = plan_entries(starts)
        window = (@day - (WINDOW - 1))..@day
        active = entries.select { _1.eaten? && window.cover?(_1.planned_on) }.map(&:user_id).uniq
        attrs = { enough_data: false, active_users: nil, new_users: nil, dropped_users: nil, meals_eaten_pct: nil, streak_buckets: nil, weight_change_buckets: nil, top_swapped_recipes: nil, worst_rated_recipes: nil }
        attrs = metrics(starts, entries, active, window) if active.size >= K
        stat = CreatorPlanStat.find_or_initialize_by(creator_plan: @plan, day: @day)
        stat.update!(attrs)
        stat
      rescue ActiveRecord::RecordNotUnique
        retry
      end

      private

      # Plan entries of the sharing people, inside each person's own plan period, up to `day`.
      def plan_entries(starts)
        return [] if starts.empty?

        last = starts.values.max + @plan.days_count
        MealPlanEntry.where(user_id: starts.keys, source: "creator_plan", planned_on: starts.values.min..[ last, @day ].min)
                     .to_a.select { |e| (s = starts[e.user_id]) && e.planned_on >= s && e.planned_on < s + @plan.days_count && e.planned_on <= @day }
      end

      def metrics(starts, entries, active, window)
        ids = starts.keys
        due = entries.size
        eaten = entries.count(&:eaten?)
        {
          enough_data: true,
          active_users: coarse(active.size),
          new_users: coarse(starts.count { |_, s| window.cover?(s) }),
          dropped_users: coarse(dropped(ids, starts)),
          meals_eaten_pct: due.zero? ? nil : (eaten * 100.0 / due).round(1),
          streak_buckets: streaks(active),
          weight_change_buckets: weight_change(starts),
          top_swapped_recipes: swapped(starts, entries),
          worst_rated_recipes: worst_rated(ids)
        }
      end

      # Counts under K are hidden, the rest is rounded to 5 so two days cannot be subtracted to find one person.
      def coarse(n) = n < K ? nil : (n / 5.0).round * 5

      def hide_small(hash) = hash.transform_values { _1 < K ? nil : (_1 / 5.0).round * 5 }

      def dropped(ids, starts)
        last_log = FoodLogEntry.where(user_id: ids).group(:user_id).maximum(:eaten_on)
        ids.count { |id| starts[id] <= @day - DROP_AFTER && (last_log[id].nil? || last_log[id] < @day - DROP_AFTER + 1) }
      end

      def streaks(active)
        dates = FoodLogEntry.where(user_id: active, eaten_on: (@day - 60)..@day).distinct.pluck(:user_id, :eaten_on).group_by(&:first).transform_values { |r| r.map(&:last).to_set }
        buckets = { "0" => 0, "1_6" => 0, "7_29" => 0, "30_plus" => 0 }
        active.each do |id|
          set = dates[id] || Set.new
          n = 0
          n += 1 while set.include?(@day - n)
          key = n.zero? ? "0" : n < 7 ? "1_6" : n < 30 ? "7_29" : "30_plus"
          buckets[key] += 1
        end
        hide_small(buckets)
      end

      def weight_change(starts)
        changes = starts.filter_map do |id, started|
          w = BodyMeasurement.where(user_id: id).where.not(weight_kg: nil).where(measured_on: started..@day).order(:measured_on).pluck(:weight_kg)
          (w.last - w.first).to_f if w.size >= 2
        end
        return nil if changes.size < K_WEIGHT

        loss = ->(x) { -x }
        hide_small(
          "gain_or_same" => changes.count { _1 >= 0 }, "loss_0_2" => changes.count { loss.(_1) > 0 && loss.(_1) < 2 },
          "loss_2_5" => changes.count { loss.(_1) >= 2 && loss.(_1) < 5 }, "loss_5_plus" => changes.count { loss.(_1) >= 5 }
        ).merge("people" => (changes.size / 5.0).round * 5)
      end

      # Recipes people replaced in their slot (the entry holds another recipe than the plan says), by distinct people.
      def swapped(starts, entries)
        expected = @plan.entries.includes(:recipe).group_by { [ _1.day_index, _1.meal_type ] }
        counts = Hash.new { |h, k| h[k] = Set.new }
        entries.each do |e|
          plan_entries = expected[[ (e.planned_on - starts[e.user_id]).to_i + 1, e.meal_type ]] || next
          next if plan_entries.any? { _1.recipe_id == e.recipe_id }

          plan_entries.each { counts[_1.recipe.name] << e.user_id }
        end
        counts.map { |name, users| { "name" => name, "people" => users.size } }.select { _1["people"] >= K }.sort_by { -_1["people"] }.first(10)
      end

      def worst_rated(ids)
        rows = RecipeRating.where(user_id: ids, recipe_id: @plan.entries.select(:recipe_id)).group(:recipe_id).having("COUNT(*) >= ?", K).pluck(:recipe_id, Arel.sql("AVG(score)"), Arel.sql("COUNT(*)"))
        names = Recipe.where(id: rows.map(&:first)).pluck(:id, :name).to_h
        rows.map { |id, avg, n| { "name" => names[id], "avg" => avg.to_f.round(2), "ratings" => n } }.select { _1["avg"] < 0 }.sort_by { _1["avg"] }.first(5)
      end
    end

    # Read-only series for charts: one row per cached day in the range (days without a row are skipped).
    class Series
      def self.call(plan:, from:, to:)
        CreatorPlanStat.where(creator_plan: plan, day: from..to).order(:day)
      end
    end
  end
end
