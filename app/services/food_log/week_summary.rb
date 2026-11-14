module FoodLog
  # Read-only summary of the 7 days (Monday to Sunday) of the week containing `date`
  # (Date or ISO 8601 string; default today in the user's time zone). One query for all 7 days.
  #
  # Each day has `date`, `kcal`, `protein` and a `status`: :empty (nothing eaten), :partial (below
  # the goal by more than 5%), :on_target (within +-5% of the kcal goal) or :over (above +5%).
  # Without a kcal goal a day with entries is :no_goal.
  # `average_kcal` is over days with entries only (nil when there are none), `days_on_target` counts
  # :on_target days. Failures: missing user (:user_required), bad date (:invalid_date).
  class WeekSummary
    TOLERANCE = BigDecimal("0.05")
    Day = Data.define(:date, :kcal, :protein, :status)
    Result = Data.define(:week_start, :days, :average_kcal, :days_on_target, :goals, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: nil)
      @user = user
      @date = date
    end

    def call
      return failure(:user_required) if @user.nil?

      date = @date.nil? ? Entries.today_for(@user) : Entries.parse_date(@date)
      return failure(:invalid_date) if date.nil? || date.year < 2000 || date.year > 2100

      start = date.beginning_of_week(:monday)
      sums = FoodLogEntry.where(user_id: @user.id, eaten_on: start..(start + 6)).group(:eaten_on)
                         .pluck(:eaten_on, Arel.sql("SUM(food_log_entries.kcal)"), Arel.sql("SUM(food_log_entries.protein)"))
                         .to_h { |d, k, p| [ d, [ k.to_d, p.to_d ] ] }
      goals = UserGoal.find_by(user_id: @user.id)
      days = (0..6).map do |i|
        d = start + i
        kcal, protein = sums.fetch(d, [ BigDecimal("0"), BigDecimal("0") ])
        Day.new(date: d, kcal:, protein:, status: status(sums.key?(d), kcal, goals))
      end
      eaten = days.reject { _1.status == :empty }
      average = eaten.empty? ? nil : eaten.sum(BigDecimal("0")) { _1.kcal } / eaten.size
      Result.new(week_start: start, days:, average_kcal: average, days_on_target: days.count { _1.status == :on_target }, goals:, error: nil)
    end

    private

    def status(any, kcal, goals)
      return :empty unless any
      return :no_goal if goals.nil? || goals.calorie_goal.to_d <= 0

      goal = goals.calorie_goal.to_d
      return :on_target if (kcal - goal).abs <= goal * TOLERANCE

      kcal > goal ? :over : :partial
    end

    def failure(error)
      Result.new(week_start: nil, days: [], average_kcal: nil, days_on_target: 0, goals: nil, error:)
    end
  end
end
