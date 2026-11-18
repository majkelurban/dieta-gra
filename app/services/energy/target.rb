module Energy
  # Read-only: what the user should burn per day to follow the chosen goal mode. Nothing is stored.
  # Daily change = pace x 7700 kcal/kg / 7 (minus = deficit). The fast pace is capped at 1% of body weight per week.
  # Intake is the user's calorie goal, so the total burn to aim for is `calorie_goal - daily_delta` (never below the BMR);
  # what the BMR does not cover has to come from movement, shown as steps. Without a mode, goal or profile data: nil values.
  # Result: mode, daily_delta (kcal, minus = deficit), pace_kg_week, target_total, activity_kcal, extra_kcal (burned above the target total: room to eat more), workouts_kcal (logged that day,
  # already taken off before steps_needed), steps_needed,
  # weeks_to_goal (nil without a weight goal), aggressive (fast mode), below_bmr (calorie goal under the BMR),
  # goal_reached, missing, error.
  class Target
    KCAL_PER_KG = 7700
    PACE_KG_WEEK = { "lose" => 0.5, "lose_fast" => 1.0, "gain" => 0.25 }.freeze
    MAX_WEEKLY_FRACTION = 0.01 # of body weight

    Result = Data.define(:mode, :daily_delta, :pace_kg_week, :target_total, :activity_kcal, :workouts_kcal, :extra_kcal, :steps_needed, :weeks_to_goal,
                         :aggressive, :below_bmr, :goal_reached, :missing, :error) do
      def success? = error.nil?
      def target? = !target_total.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: :today, burn: nil)
      @user = user
      @date = date
      @burn = burn
    end

    def call
      return failure(:user_required) if @user.nil?

      goal = @user.user_goal
      mode = goal&.goal_mode
      return failure(nil, mode:) if mode.nil?

      burn = @burn || DailyBurn.call(user: @user, date: @date)
      return failure(burn.error, mode:) unless burn.success?

      weight = latest_weight(burn.date)
      kg = weight || Met::DEFAULT_WEIGHT_KG
      reached = reached?(mode, goal.weight_goal_kg, weight)
      pace = reached ? 0.0 : pace_for(mode, kg)
      delta = (mode == "gain" ? 1 : -1) * (pace * KCAL_PER_KG / 7.0)
      delta = delta.round
      return Result.new(**blank(mode), daily_delta: delta, pace_kg_week: pace, goal_reached: reached, missing: burn.missing, aggressive: false, below_bmr: false) if burn.bmr.nil?

      total = [ goal.calorie_goal - delta, burn.bmr ].max.round
      activity = [ total - burn.bmr, 0 ].max.round
      per_step = Met.walking_kcal(steps: 1000, weight_kg: kg) / 1000.0
      workouts = burn.workouts.sum { _1[:kcal] }.round
      remaining = [ activity - workouts, 0 ].max
      usual = burn.goal_total.to_f # resting + the user's usual steps (steps goal): not "extra" for someone who always walks that much
      extra = burn.total && !reached ? [ (burn.total - [ total, usual ].max).round, 0 ].max : 0
      steps = per_step.positive? ? ((remaining / per_step) / 100.0).round * 100 : nil
      Result.new(mode:, daily_delta: delta, pace_kg_week: pace, target_total: total, activity_kcal: activity, workouts_kcal: workouts, extra_kcal: extra, steps_needed: steps,
                 weeks_to_goal: weeks_to_goal(mode, goal.weight_goal_kg, weight, pace), aggressive: mode == "lose_fast" && !reached,
                 below_bmr: goal.calorie_goal < burn.bmr, goal_reached: reached, missing: burn.missing, error: nil)
    end

    private

    def latest_weight(date)
      @user.body_measurements.where(measured_on: ..date).where.not(weight_kg: nil).order(measured_on: :desc).limit(1).pick(:weight_kg)&.to_f
    end

    def pace_for(mode, kg)
      pace = PACE_KG_WEEK.fetch(mode, 0.0)
      mode.start_with?("lose") ? [ pace, (kg * MAX_WEEKLY_FRACTION).round(2) ].min : pace
    end

    def reached?(mode, goal_kg, weight)
      return false if goal_kg.nil? || weight.nil?

      mode.start_with?("lose") ? weight <= goal_kg.to_f : (mode == "gain" ? weight >= goal_kg.to_f : false)
    end

    def weeks_to_goal(mode, goal_kg, weight, pace)
      return nil if goal_kg.nil? || weight.nil? || pace.to_f <= 0 || mode == "maintain"

      ((goal_kg.to_f - weight).abs / pace).round(6).ceil
    end

    def blank(mode)
      { mode:, daily_delta: nil, pace_kg_week: nil, target_total: nil, activity_kcal: nil, workouts_kcal: 0, extra_kcal: 0, steps_needed: nil, weeks_to_goal: nil, error: nil }
    end

    def failure(error, mode: nil)
      Result.new(**blank(mode), error:, aggressive: false, below_bmr: false, goal_reached: false, missing: [])
    end
  end
end
