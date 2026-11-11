module FoodLog
  # Read-only summary of one day of the food log: totals, totals per meal type and the
  # difference to the user's daily goals. Nothing is stored; it is always computed.
  #
  # `date` defaults to today in the user's time zone (Date or ISO 8601 string). Unlike logging,
  # any valid date is allowed, so past days can be viewed freely.
  #
  # `remaining` is goal minus eaten (negative = exceeded) for kcal and protein, and for fat and
  # carbs only when the user set those goals (otherwise nil). Without a goal record `remaining`
  # is nil entirely.
  #
  # `by_meal` keeps the canonical meal order (breakfast, lunch, dinner, snack). Sums are exact
  # (columns are decimal(8,1)). On `:user_required` the `date` is nil.
  #
  # Returns a Result: `date`, `totals`, `by_meal` (hash meal_type => totals, only meals with entries),
  # `entries_count`, `goals`, `remaining`, `error` and `success?`. Failures: missing user, bad date.
  class DailySummary
    NUTRIENTS = %i[kcal protein fat carbs fiber].freeze
    Totals = Data.define(*NUTRIENTS)
    Remaining = Data.define(:kcal, :protein, :fat, :carbs)
    Result = Data.define(:date, :totals, :by_meal, :entries_count, :goals, :remaining, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: nil)
      @user = user
      @date = date
    end

    def call
      return failure(:user_required) if @user.nil?

      date = resolve_date
      return failure(:invalid_date) if date.nil?

      rows = FoodLogEntry.where(user_id: @user.id, eaten_on: date).group(:meal_type)
                         .pluck(:meal_type, Arel.sql("COUNT(*)"), *NUTRIENTS.map { |n| Arel.sql("SUM(food_log_entries.#{n})") })
      count = 0
      by_meal = rows.sort_by { |r| Recipe::MEAL_TYPES.index(r[0]) || Recipe::MEAL_TYPES.size }.to_h do |meal, n, *sums|
        count += n
        [ meal, Totals.new(*sums.map(&:to_d)) ]
      end
      totals = Totals.new(*NUTRIENTS.map { |n| by_meal.values.sum(BigDecimal("0")) { |t| t.public_send(n) } })
      goals = UserGoal.find_by(user_id: @user.id)

      Result.new(date:, totals:, by_meal:, entries_count: count, goals:, remaining: remaining(goals, totals), error: nil)
    end

    private

    def resolve_date
      case @date
      when nil then Entries.today_for(@user)
      when DateTime then nil
      when Date then @date
      when String then parse_iso(@date)
      end
    end

    def parse_iso(value)
      Date.iso8601(value)
    rescue Date::Error
      nil
    end

    def remaining(goals, totals)
      return nil if goals.nil?

      Remaining.new(kcal: goals.calorie_goal - totals.kcal, protein: goals.protein_goal_g - totals.protein,
                    fat: goals.fat_goal_g && goals.fat_goal_g - totals.fat,
                    carbs: goals.carbs_goal_g && goals.carbs_goal_g - totals.carbs)
    end

    def failure(error)
      Result.new(date: nil, totals: nil, by_meal: {}, entries_count: 0, goals: nil, remaining: nil, error:)
    end
  end
end
