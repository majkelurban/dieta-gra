module MealPlans
  # Adds an amount of a product to a slot of a day. It always goes to the plan (any day, past or
  # future); the user marks it eaten on the main view, same as a meal (MealPlans::MarkEaten).
  # Returns MealPlans::AddProductEntry's result.
  class RecordProduct
    def self.call(...) = new(...).call

    def initialize(user:, product:, grams:, date:, meal_type:)
      @user = user
      @product = product
      @grams = grams
      @date = date
      @meal_type = meal_type
    end

    def call
      AddProductEntry.call(user: @user, product: @product, grams: @grams, planned_on: @date, meal_type: @meal_type)
    end
  end
end
