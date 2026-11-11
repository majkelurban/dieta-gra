module MealPlans
  # `entry` is the plan entry (with errors on failure), `food_log_entry` and `shortfalls` (pantry
  # amounts that were missing when eating) are set by MarkEaten, `count` by Adjust.
  Result = Data.define(:entry, :food_log_entry, :count, :shortfalls, :success) do
    def initialize(entry: nil, food_log_entry: nil, count: nil, shortfalls: [], success:) = super
    def success? = success
  end
end
