module MealPlans
  # `entry` is the plan entry (with errors on failure). Set by MarkEaten: `food_log_entry` and
  # `shortfalls` (pantry amounts missing when eating). By Adjust: `count`. By AddEntry: `overdue`
  # (earlier, still unmarked entries the user has to decide about).
  Result = Data.define(:entry, :food_log_entry, :count, :shortfalls, :overdue, :success) do
    def initialize(entry: nil, food_log_entry: nil, count: nil, shortfalls: [], overdue: [], success:) = super
    def success? = success
  end
end
