module Game
  # Bosses of the goal (lose / gain a weight). Count = round(2 * sqrt(kg to go)), 3..20, thresholds evenly spread between the
  # current weight and the goal, the last boss is the finale. The best weight since the bosses were built defeats them in order.
  # Defeated bosses stay defeated and pay XP once. A goal change rebuilds only the bosses that are still alive, counted from
  # the current weight. Nothing here ever takes anything away from the user.
  class Bosses
    MIN = 3
    MAX = 20
    # Extra damage, in kg-equivalents, so progress shows more often than the scale alone (all caps keep it honest).
    CM_PER_KG = 2.0            # 1 cm of waist/belly lost (lose) or arm/chest gained (gain) = 0.5 kg
    CM_CAP_KG = 5.0
    BURN_KCAL_PER_KG = 30_800  # kcal burned by steps and workouts since the boss started = 1 kg
    BURN_CAP_KG = 3.0
    WORKOUT_KG = 0.05          # gain: a finished workout
    PROTEIN_DAY_KG = 0.05      # gain: a day at the protein goal
    GAIN_CAP_KG = 3.0
    LOOKBACK_DAYS = 60
    SEASON_DAYS = 15           # maintain: days with the meals quest done in the month
    SEASON_TOLERANCE_KG = 1.0

    def self.call(...) = new(...).call

    def self.count_for(kg) = (2 * Math.sqrt(kg.to_f)).round.clamp(MIN, MAX)

    def initialize(user:)
      @user = user
    end

    def call
      @user.with_lock do
        goal = @user.user_goal
        mode = mode_for(goal&.goal_mode)
        weight = latest_weight
        next unless mode && weight

        next seasons(weight) if mode == "maintain"
        next unless goal.weight_goal_kg

        rebuild(mode, goal.weight_goal_kg, weight) if stale?(mode, goal.weight_goal_kg)
        defeat(mode)
      end
    end

    # What the live bosses are hit with: the best weight since they started moved by the bonus damage (see the caps above).
    def progress_value(mode)
      value = best(mode)
      return unless value

      bonus = bonus_kg(mode)
      mode == "lose" ? value - bonus : value + bonus
    end

    # Days of the month done so far for the season boss.
    def season_days(boss) = month_days(boss.started_on)

    # Best weight since the live bosses started (lowest for lose, highest for gain), else the latest one.
    def best(mode)
      scope = @user.body_measurements.where.not(weight_kg: nil)
      scope = scope.where(measured_on: since..) if since
      mode == "lose" ? scope.minimum(:weight_kg) : scope.maximum(:weight_kg)
    end

    private

    def mode_for(goal_mode)
      case goal_mode
      when "lose", "lose_fast" then "lose"
      when "gain" then "gain"
      when "maintain" then "maintain"
      end
    end

    def since = @user.game_bosses.alive.minimum(:started_on)

    def bonus_kg(mode)
      from = since
      return 0.0 unless from

      @bonus ||= {}
      @bonus[mode] ||= mode == "lose" ? lose_bonus(from) : gain_bonus(from)
    end

    def measured(from)
      rows = @user.body_measurements.where(measured_on: from..).order(:measured_on)
      [ rows.first, rows.last ]
    end

    def cm_bonus(fields, from, sign)
      first, last = measured(from)
      return 0.0 unless first && last && first != last

      cm = fields.filter_map { |f| first[f] && last[f] && sign * (first[f] - last[f]) }.max.to_f
      (cm / CM_PER_KG).clamp(0.0, CM_CAP_KG)
    end

    def days_since(from)
      today = FoodLog::Entries.today_for(@user)
      ([ from, today - LOOKBACK_DAYS ].max..today).to_a
    end

    def lose_bonus(from)
      burned = days_since(from).sum do |d|
        r = Energy::DailyBurn.call(user: @user, date: d)
        r.success? ? r.steps.to_f + r.workouts.sum { _1[:kcal].to_f } : 0.0
      end
      cm_bonus(%i[waist_cm belly_cm], from, 1) + [ burned / BURN_KCAL_PER_KG, BURN_CAP_KG ].min
    end

    def gain_bonus(from)
      days = days_since(from)
      return 0.0 if days.empty?

      workouts = @user.workouts.where(performed_on: days.first..days.last).where.not(finished_at: nil).count
      protein = days.count do |d|
        r = FoodLog::DailySummary.call(user: @user, date: d)
        r.error.nil? && r.remaining && r.remaining.protein <= 0 && r.entries_count.positive?
      end
      cm_bonus(%i[left_arm_cm right_arm_cm chest_cm], from, -1) + [ workouts * WORKOUT_KG + protein * PROTEIN_DAY_KG, GAIN_CAP_KG ].min
    end

    # Maintain: one boss per month, defeated at the end of the month by holding the weight (+-1 kg of the first weight of the
    # month) and doing the meals quest on SEASON_DAYS days. A missed month just disappears, nothing is taken.
    def seasons(weight)
      today = FoodLog::Entries.today_for(@user)
      @user.game_bosses.alive.where.not(mode: "maintain").delete_all
      @user.game_bosses.alive.where(mode: "maintain").where(started_on: ...today.beginning_of_month).order(:position).each { close_season(_1) }
      return if @user.game_bosses.where(mode: "maintain", started_on: today.beginning_of_month).exists?

      anchor = @user.body_measurements.where(measured_on: today.beginning_of_month..).where.not(weight_kg: nil).order(:measured_on).pick(:weight_kg) || weight
      @user.game_bosses.create!(position: @user.game_bosses.maximum(:position).to_i + 1, name: BossNames::SEASONS[today.month - 1], mode: "maintain",
                                final: false, from_value: anchor, to_value: anchor, started_on: today.beginning_of_month)
    end

    def month_days(start)
      @user.game_events.where(kind: "quest_daily").where("key LIKE ?", "quest:daily:%:meals").where(occurred_on: start..start.end_of_month).count
    end

    def close_season(boss)
      range = boss.started_on..boss.started_on.end_of_month
      weights = @user.body_measurements.where(measured_on: range).where.not(weight_kg: nil).pluck(:weight_kg)
      held = weights.any? && weights.all? { (_1 - boss.from_value).abs <= SEASON_TOLERANCE_KG }
      return boss.destroy! unless held && month_days(boss.started_on) >= SEASON_DAYS

      GameBoss.transaction do
        boss.update!(defeated_on: range.last)
        Award.call(user: @user, kind: :boss, key: "boss:#{boss.id}", date: range.last)
      end
    end

    def latest_weight = @user.body_measurements.where.not(weight_kg: nil).order(measured_on: :desc).pick(:weight_kg)

    # Stale: no bosses yet, or the last one belongs to another mode or another goal weight (the last boss always sits on the goal).
    def stale?(mode, target)
      last = @user.game_bosses.order(:position).last
      last.nil? || last.mode != mode || last.to_value != target
    end

    def reached?(mode, target)
      latest = latest_weight
      mode == "lose" ? latest <= target : latest >= target
    end

    def rebuild(mode, target, weight)
      @user.game_bosses.alive.delete_all
      return if reached?(mode, target)

      @user.game_bosses.transaction do
        taken = @user.game_bosses.maximum(:position).to_i
        count = self.class.count_for((weight - target).abs)
        names = BossNames.pick(mode, count + taken_names(taken))[taken_names(taken), count]
        step = (target - weight).to_d / count
        count.times do |i|
          @user.game_bosses.create!(position: taken + i + 1, name: names[i], mode:, final: i == count - 1,
                                    from_value: (weight + step * i).round(1), to_value: i == count - 1 ? target : (weight + step * (i + 1)).round(1),
                                    started_on: FoodLog::Entries.today_for(@user))
        end
      end
    end

    # Names continue after the defeated ones, so a goal change does not bring the weakest boss back.
    def taken_names(taken) = [ taken, 0 ].max.clamp(0, 25 - MIN)

    def defeat(mode)
      value = progress_value(mode)
      return unless value

      @user.game_bosses.alive.where(mode:).order(:position).each do |boss|
        break unless mode == "lose" ? value <= boss.to_value : value >= boss.to_value

        GameBoss.transaction do
          boss.update!(defeated_on: FoodLog::Entries.today_for(@user))
          Award.call(user: @user, kind: boss.final ? :boss_final : :boss, key: "boss:#{boss.id}", date: boss.defeated_on)
        end
      end
    end
  end
end
