module FoodLog
  # Logs ONE eaten portion of a recipe as a snapshot. The recipe must be visible to the user.
  # `target_kcal` is the energy of the portion (see Recipes::Scale); without it the recipe is
  # logged at its own base grams. `eaten_on` defaults to today in the user's time zone; it
  # cannot be in the future or more than 30 days back. `meal_type` defaults to the recipe's.
  #
  # Returns a Result with `entry` and `success?`. A missing user or recipe, an invisible
  # recipe, a recipe that cannot be calculated and validation failures give a failed Result.
  class LogRecipe
    Result = Data.define(:entry, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, target_kcal: nil, eaten_on: nil, meal_type: nil)
      @user = user
      @recipe = recipe
      @target_kcal = target_kcal
      @eaten_on = eaten_on
      @meal_type = meal_type
    end

    def call
      entry = FoodLogEntry.new(kind: "recipe", meal_type: @meal_type || @recipe&.meal_type)
      return Entries.fail(entry, :user, :required) if @user.nil?
      return Entries.fail(entry, :recipe, :required) if @recipe.nil?
      return Entries.fail(entry, :base, :not_visible) unless Recipe.visible_to(@user).exists?(@recipe.id)

      scaled = Recipes::Scale.call(recipe: @recipe, target_kcal: @target_kcal || base_kcal)
      return Entries.fail(entry, :base, :cannot_scale) unless scaled.success?

      t = scaled.totals
      entry.assign_attributes(user: @user, recipe: @recipe, name: @recipe.name, grams: scaled.lines.sum(&:grams),
                              kcal: t.kcal, protein: t.protein, fat: t.fat, carbs: t.carbs, fiber: t.fiber)
      Entries.save(entry, @user, @eaten_on)
    end

    private

    def base_kcal
      @recipe.ingredients.includes(:product).sum { |i| i.product.kcal_100g * i.grams / 100 }
    end
  end
end
