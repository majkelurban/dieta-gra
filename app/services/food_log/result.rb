module FoodLog
  # `deviation_kcal` is only set by LogRecipe when a target was requested (stored kcal minus target).
  Result = Data.define(:entry, :success, :deviation_kcal) do
    def initialize(entry:, success:, deviation_kcal: nil) = super
    def success? = success
  end
end
