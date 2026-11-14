module MealPlans
  # "Fit to goal": recalculates the CHOSEN, not yet eaten entries of one day so that the whole day
  # lands on the user's calorie goal.
  #
  #   budget = goal - eaten - (not eaten entries that were NOT chosen, as they are now)
  #
  # The budget is split between the chosen entries in proportion to their current energy, so a big
  # dinner stays bigger than a breakfast. Each new target is rounded to 5 kcal and checked with
  # Recipes::Scale; the stored value is the target (energy of ONE portion), as everywhere else.
  # Eaten entries and entries that were not chosen are never changed. A planned product amount is
  # fixed: it is never chosen and counts toward the unchosen part of the day.
  #
  # `apply: false` (default) only calculates, for a preview. `apply: true` saves in one
  # transaction under the per-user lock: the entries are locked and re-read first, the new targets
  # are computed from that fresh state, and their pantry reservations are dropped (the next
  # Pantry::Allocate makes new ones), as in Adjust. All or nothing.
  #
  # `date` is a Date or ISO 8601 string, today or later and within the plannable range; `entry_ids`
  # are ids of this user's not eaten entries on that day (at most MAX_ENTRIES).
  #
  # Every result carries a `digest` of the planned targets. The preview hands it to the user's
  # form and the save passes it back as `digest:`; when the day changed in between (something was
  # eaten, the goal changed, ...) the digest differs and nothing is saved (:changed).
  #
  # Result: `rows` (Row: entry, from_kcal, to_kcal, actual_kcal = what Scale really gives),
  # `goal`, `eaten`, `fixed`, `budget`, `day_total` (eaten + fixed + actual), `saved` and `error`:
  # :user_required, :invalid_date, :no_goal, :no_entries (nothing chosen or too many), :not_found (an
  # id is not a not eaten entry of that day), :no_budget (less than STEP kcal per chosen meal is
  # left), :cannot_calculate (`failed_entry`, chosen or not, cannot be calculated), :cannot_scale
  # (`failed_entry` does not work at its new target), :off_target (the recipes cannot reach the goal
  # within TOLERANCE) and :changed (the digest does not match, see above).
  class FitToGoal
    STEP = 5
    MAX_ENTRIES = 100
    # The day may end this far from the goal (recipes have minimums, fixed ingredients, rounding).
    TOLERANCE = ->(goal) { [ 25, goal * 0.02 ].max }

    Row = Data.define(:entry, :from_kcal, :to_kcal, :actual_kcal)
    Result = Data.define(:rows, :goal, :eaten, :fixed, :budget, :day_total, :saved, :failed_entry, :error) do
      def success? = error.nil?
      def digest = Digest::SHA256.hexdigest(([ goal, eaten, fixed ] + rows.flat_map { [ _1.entry.id, _1.to_kcal ] }).join("|"))
    end

    def self.call(...) = new(...).call

    def initialize(user:, date:, entry_ids:, apply: false, digest: nil)
      @user = user
      @date = date
      @entry_ids = Array(entry_ids).map(&:to_s).uniq
      @apply = apply
      @digest = digest
    end

    def call
      return failure(:user_required) if @user.nil?

      date = FoodLog::Entries.parse_date(@date)
      today = FoodLog::Entries.today_for(@user)
      return failure(:invalid_date) if date.nil? || date < today || !Support.plannable?(date, today)
      return failure(:no_entries) if @entry_ids.empty? || @entry_ids.size > MAX_ENTRIES

      @apply ? apply(date) : compute(date)
    end

    private

    def apply(date)
      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_user(@user)
        Pantry::Support.lock_items(@user).pluck(:id)
        # Lock order: user, pantry rows, entries (same as MarkEaten and Allocate). All uneaten entries
        # of the day are locked, not only the chosen ones, because the unchosen ones feed the budget.
        # Food eaten meanwhile is not locked; the digest check below catches that.
        MealPlanEntry.uneaten.where(user_id: @user.id, planned_on: date).order(:id).lock.pluck(:id)
        result = compute(date)
        result = result.with(error: :changed) if result.success? && @digest.present? && @digest != result.digest
        raise ActiveRecord::Rollback unless result.success?

        save(result.rows)
        result = result.with(saved: true)
      end
      result
    end

    def save(rows)
      now = Time.current
      # update_all skips validations on purpose: Scale accepted the target and it is in 1..100000.
      rows.each { |row| MealPlanEntry.where(id: row.entry.id).update_all(target_kcal: row.to_kcal, updated_at: now) }
      PantryAllocation.where(meal_plan_entry_id: rows.map { _1.entry.id }).delete_all
    end

    def compute(date)
      goal = UserGoal.find_by(user_id: @user.id)&.calorie_goal
      return failure(:no_goal) if goal.nil?

      entries = @user.meal_plan_entries.uneaten.for_day(date).ordered.includes(:product, :exclusions, recipe: { ingredients: :product }).to_a
      chosen = entries.select { @entry_ids.include?(_1.id.to_s) }
      # A product amount is fixed, so it cannot be chosen; it counts as a fixed part of the day.
      return failure(:not_found) if chosen.size != @entry_ids.size || chosen.any?(&:product?)

      eaten = FoodLog::DailySummary.call(user: @user, date:).totals.kcal
      unchosen = (entries - chosen).to_h { [ _1, current_kcal(_1) ] }
      bad = unchosen.find { |_, kcal| kcal.nil? }
      return failure(:cannot_calculate, goal:, eaten:, failed_entry: bad.first) if bad

      fixed = unchosen.values.sum(BigDecimal("0"))
      budget = goal - eaten - fixed
      return failure(:no_budget, goal:, eaten:, fixed:, budget:) if budget < chosen.size * STEP

      build(chosen, goal:, eaten:, fixed:, budget:)
    end

    def build(chosen, goal:, eaten:, fixed:, budget:)
      current = chosen.to_h { [ _1, current_kcal(_1) ] }
      bad = current.find { |_, kcal| kcal.nil? || !kcal.positive? }
      return failure(:cannot_calculate, goal:, eaten:, fixed:, budget:, failed_entry: bad.first) if bad

      total = current.values.sum
      rows = []
      current.each do |entry, kcal|
        target = [ ((budget * kcal / total) / STEP).round * STEP, STEP ].max
        scaled = Recipes::Scale.call(recipe: entry.recipe, target_kcal: target, exclude: entry.excluded_ingredient_ids)
        return failure(:cannot_scale, goal:, eaten:, fixed:, budget:, failed_entry: entry) unless scaled.success?

        rows << Row.new(entry:, from_kcal: kcal.round, to_kcal: target, actual_kcal: scaled.totals.kcal)
      end
      total = eaten + fixed + rows.sum(BigDecimal("0")) { _1.actual_kcal }
      error = (total - goal).abs > TOLERANCE.call(goal) ? :off_target : nil
      Result.new(rows:, goal:, eaten:, fixed:, budget:, day_total: total, saved: false, failed_entry: nil, error:)
    end

    # What the entry gives now: its target calculated by Scale, or the recipe as stored. nil when
    # it cannot be calculated.
    def current_kcal(entry)
      if entry.product?
        (entry.product.kcal_100g * entry.grams / 100)
      elsif entry.target_kcal
        result = Recipes::Scale.call(recipe: entry.recipe, target_kcal: entry.target_kcal, exclude: entry.excluded_ingredient_ids)
        result.success? ? result.totals.kcal : nil
      else
        Recipes::KcalVariants.call(recipe: entry.recipe, exclude: entry.excluded_ingredient_ids).variants.find(&:base?)&.totals&.kcal
      end
    end

    def failure(error, goal: nil, eaten: nil, fixed: nil, budget: nil, failed_entry: nil)
      Result.new(rows: [], goal:, eaten:, fixed:, budget:, day_total: nil, saved: false, failed_entry:, error:)
    end
  end
end
