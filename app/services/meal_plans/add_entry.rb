module MealPlans
  # Plans a recipe on a day in a slot. The recipe is re-read through `Recipe.visible_to(user)`.
  # `planned_on` is required (Date or ISO 8601 string): any future day, at most 30 days back.
  # `meal_type` defaults to the recipe's; the entry goes to the end of that slot. `target_kcal`
  # (energy of one portion) is optional. `source` is manual, creator_plan or auto.
  #
  # Returns a MealPlans::Result with `entry`. Failures: missing user or recipe, invisible or deleted
  # recipe, bad date, validation errors.
  class AddEntry
    def self.call(...) = new(...).call

    def initialize(user:, recipe:, planned_on:, meal_type: nil, source: "manual", target_kcal: nil)
      @user = user
      @recipe = recipe
      @planned_on = planned_on
      @meal_type = meal_type
      @source = source
      @target_kcal = target_kcal
    end

    def call
      entry = MealPlanEntry.new(source: @source, meal_type: @meal_type || @recipe&.meal_type)
      return Support.failure(entry, :user, :required) if @user.nil?
      return Support.failure(entry, :recipe, :required) if @recipe.nil?

      date = FoodLog::Entries.parse_date(@planned_on)
      error = Support.date_error(@user, date)
      return Support.failure(entry, :planned_on, error, count: Support::MAX_DAYS_BACK) if error

      recipe = Recipe.visible_to(@user).find_by(id: @recipe.id)
      return Support.failure(entry, :base, :not_visible) if recipe.nil?

      meal_type = @meal_type || recipe.meal_type
      last = MealPlanEntry.where(user_id: @user.id, planned_on: date, meal_type:).maximum(:position)
      entry.assign_attributes(user_id: @user.id, recipe:, planned_on: date, meal_type:, position: last ? last + 1 : 0,
                              target_kcal: @target_kcal)
      saved = ActiveRecord::Base.transaction(requires_new: true) { entry.save }
      Result.new(entry:, success: saved)
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(entry, :base, :no_longer_exists)
    end
  end
end
