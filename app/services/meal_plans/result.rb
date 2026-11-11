module MealPlans
  # `entry` is the plan entry (with errors on failure), `food_log_entry` is set by MarkEaten,
  # `count` by Adjust.
  Result = Data.define(:entry, :food_log_entry, :count, :success) do
    def initialize(entry: nil, food_log_entry: nil, count: nil, success:) = super
    def success? = success
  end
end
