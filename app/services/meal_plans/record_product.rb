module MealPlans
  # Records an amount of a product in a slot of a day: a day after the user's today is planned
  # (MealPlans::AddProductEntry), today and earlier is logged as eaten (FoodLog::LogProduct).
  # Returns that service's result; use `planning?` to know which one applied.
  class RecordProduct
    def self.call(...) = new(...).call

    def self.planning?(user:, date:) = date > FoodLog::Entries.today_for(user)

    def initialize(user:, product:, grams:, date:, meal_type:)
      @user = user
      @product = product
      @grams = grams
      @date = date
      @meal_type = meal_type
    end

    def call
      if self.class.planning?(user: @user, date: @date)
        AddProductEntry.call(user: @user, product: @product, grams: @grams, planned_on: @date, meal_type: @meal_type)
      else
        FoodLog::LogProduct.call(user: @user, product: @product, grams: @grams, meal_type: @meal_type, eaten_on: @date)
      end
    end
  end
end
