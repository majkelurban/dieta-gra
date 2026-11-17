module Energy
  # Read-only estimate of the kcal burned on a day: life (BMR) + steps (+ workouts, later). Nothing is stored,
  # so a changed weight or profile works backwards. Without height or birth year the BMR is unknown (nil)
  # and only steps are counted; without any weight 80 kg is assumed (and `missing` has :weight); `missing` lists what to fill in. Weight = the latest measurement up to that day.
  # Result: bmr, steps, workouts (array, empty until trainings exist), total (nil without anything),
  # goal_total (BMR + steps at the steps goal, the target of the ring), eaten, balance (eaten - total), missing.
  class DailyBurn
    Result = Data.define(:date, :bmr, :steps, :workouts, :total, :goal_total, :eaten, :balance, :missing, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: :today)
      @user = user
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
    end

    def call
      return failure(:user_required) if @user.nil?
      return failure(:invalid_date) unless @date.is_a?(Date)

      goal = @user.user_goal
      weight = @user.body_measurements.where(measured_on: ..@date).where.not(weight_kg: nil).order(measured_on: :desc).limit(1).pick(:weight_kg)
      missing = []
      missing << :weight if weight.nil?
      weight ||= Met::DEFAULT_WEIGHT_KG
      missing << :height if goal&.height_cm.nil?
      missing << :birth_year if goal&.birth_year.nil?
      age = goal&.birth_year && (@date.year - goal.birth_year).clamp(0, 120)
      bmr = Met.bmr(weight_kg: weight, height_cm: goal&.height_cm, age:, sex: goal&.sex || "unspecified")
      steps_count = @user.step_logs.find_by(logged_on: @date)&.steps.to_i
      steps = Met.walking_kcal(steps: steps_count, weight_kg: weight)
      workouts = @user.activity_logs.where(performed_on: @date).order(:created_at).map do |l|
        { id: l.id, sport: l.sport, minutes: l.minutes, kcal: Sports.kcal(sport: l.sport, minutes: l.minutes, weight_kg: weight) }
      end
      workouts_kcal = workouts.sum { _1[:kcal] }
      total = bmr.nil? && steps.zero? && workouts.empty? ? nil : bmr.to_f + steps + workouts_kcal
      goal_steps = goal ? Met.walking_kcal(steps: goal.steps_goal, weight_kg: weight) : 0.0
      goal_total = bmr.nil? ? nil : bmr + goal_steps + workouts_kcal
      eaten = FoodLog::DailySummary.call(user: @user, date: @date).totals&.kcal.to_f
      Result.new(date: @date, bmr:, steps:, workouts:, total:, goal_total:, eaten:, balance: bmr && total && eaten - total, missing:, error: nil)
    end

    private

    def failure(error)
      Result.new(date: nil, bmr: nil, steps: 0.0, workouts: [], total: nil, goal_total: nil, eaten: 0.0, balance: nil, missing: [], error:)
    end
  end
end
