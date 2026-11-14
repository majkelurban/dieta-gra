module MealPlans
  # Days the user can copy from ("copy another day"): the last DAYS days before `date` that have plan
  # entries, newest first, each with the meal names per slot and the sum of macros of its plan entries.
  # Read-only; one DayView per day with entries (at most DAYS).
  #
  # Result: `days` (Day: date, meals (meal_type => [names]), macros (DayView::Macros)), `error`
  # (:user_required, :invalid_date) and `success?`.
  class CopyCandidates
    DAYS = 14

    Day = Data.define(:date, :meals, :macros)
    Result = Data.define(:days, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date:)
      @user = user
      @date = date
    end

    def call
      return Result.new(days: [], error: :user_required) if @user.nil?

      date = FoodLog::Entries.parse_date(@date)
      return Result.new(days: [], error: :invalid_date) if date.nil?

      dates = MealPlanEntry.where(user_id: @user.id, planned_on: (date - DAYS)...date).distinct.pluck(:planned_on).sort.reverse
      days = dates.filter_map { build(_1) }
      Result.new(days:, error: nil)
    end

    private

    def build(date)
      view = DayView.call(user: @user, date:)
      return nil unless view.success?

      items = view.slots.values.flatten
      return nil if items.empty?

      list = items.filter_map(&:macros)
      macros = DayView::Macros.new(**DayView::Macros.members.index_with { |m| list.sum(BigDecimal("0")) { |x| x.public_send(m) } })
      meals = view.slots.transform_values { |its| its.map { _1.entry.display_name } }.reject { |_, names| names.empty? }
      Day.new(date:, meals:, macros:)
    end
  end
end
