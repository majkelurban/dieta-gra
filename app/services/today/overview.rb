module Today
  # Read-only snapshot of one day for the Today screen: eaten totals and goals, steps, meals still to eat,
  # supplements and the latest weight. Nothing is stored; a fixed number of queries (no N+1).
  class Overview
    Ring = Data.define(:value, :goal) do
      def percent = goal.to_f.positive? ? [ (value.to_f * 100 / goal).round, 100 ].min : 0
    end
    Result = Data.define(:date, :kcal, :protein, :steps, :meals_left, :meals_total, :supplements, :weight, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: nil)
      @user = user
      @date = date
    end

    def call
      return failure(:user_required) if @user.nil?

      day = MealPlans::DayView.call(user: @user, date: @date)
      return failure(day.error) unless day.success?

      goals = day.goals
      steps = @user.step_logs.find_by(logged_on: day.date)&.steps.to_i
      items = day.slots.values.flatten
      supplements = day.date <= day.today ? Supplements::DayStatus.call(user: @user, date: day.date) : nil
      weight = @user.body_measurements.where.not(weight_kg: nil).order(measured_on: :desc).limit(1).pick(:weight_kg, :measured_on)

      Result.new(
        date: day.date,
        kcal: Ring.new(value: day.eaten.totals.kcal.to_f, goal: goals&.calorie_goal),
        protein: Ring.new(value: day.eaten.totals.protein.to_f, goal: goals&.protein_goal_g),
        steps: Ring.new(value: steps, goal: goals&.steps_goal),
        meals_left: items.reject(&:eaten?), meals_total: items.size,
        supplements:, weight:, error: nil
      )
    end

    private

    def failure(error)
      Result.new(date: nil, kcal: nil, protein: nil, steps: nil, meals_left: [], meals_total: 0, supplements: nil, weight: nil, error:)
    end
  end
end
