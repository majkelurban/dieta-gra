module FoodLog
  # Logs ONE eaten portion of a recipe as a snapshot. The recipe is re-read from the database
  # through `Recipe.visible_to(user)`, so only stored data is ever logged.
  #
  # Without `target_kcal` the recipe is logged exactly as stored (its own grams). With
  # `target_kcal` (energy of the portion) it is calculated by Recipes::Scale; the stored kcal is
  # what is actually eaten and `Result#deviation_kcal` tells how far it is from the target.
  # `eaten_on` defaults to today in the user's time zone (Date or ISO 8601 string; no future,
  # any day in the past, never the future). `meal_type` defaults to the recipe's.
  #
  # `exclude` (ingredient ids) are left out of what is logged (from a plan entry with "no onion").
  #
  # Returns a FoodLog::Result. Failures: missing user or recipe, invisible or deleted recipe,
  # recipe that cannot be calculated, bad date or target, validation errors.
  class LogRecipe
    def self.call(...) = new(...).call

    def initialize(user:, recipe:, target_kcal: nil, eaten_on: nil, meal_type: nil, exclude: [])
      @user = user
      @recipe = recipe
      @target_kcal = target_kcal
      @eaten_on = eaten_on
      @meal_type = meal_type
      @exclude = Array(exclude)
    end

    def call
      entry = FoodLogEntry.new(kind: "recipe", meal_type: @meal_type || @recipe&.meal_type)
      return Entries.failure(entry, :user, :required) if @user.nil?
      return Entries.failure(entry, :recipe, :required) if @recipe.nil?

      date, date_error = Entries.resolve_date(@user, @eaten_on)
      return Entries.date_failure(entry, date, date_error) if date_error

      recipe = Recipe.visible_to(@user).find_by(id: @recipe.id)
      return Entries.failure(entry, :base, :not_visible) if recipe.nil?

      entry.meal_type = @meal_type || recipe.meal_type
      snapshot = @target_kcal.nil? ? stored_snapshot(recipe) : scaled_snapshot(recipe, entry)
      return snapshot if snapshot.is_a?(Result)
      return Entries.failure(entry, :base, :cannot_scale) if snapshot.nil?

      entry.assign_attributes(user: @user, recipe:, name: recipe.name, eaten_on: date, **snapshot.except(:deviation))
      result = Entries.save(entry)
      Result.new(entry:, success: result.success?, deviation_kcal: snapshot[:deviation])
    end

    private

    def stored_snapshot(recipe)
      ingredients = recipe.ingredients.includes(:product).to_a.reject { @exclude.include?(_1.id) }
      return nil if ingredients.empty?

      sum = ->(attr) { ingredients.sum { |i| (i.product.public_send(attr) || 0) * i.grams / 100 }.round(1) }
      { grams: ingredients.sum(&:grams), kcal: sum.(:kcal_100g), protein: sum.(:protein_100g), fat: sum.(:fat_100g),
        carbs: sum.(:carbs_100g), fiber: sum.(:fiber_100g), deviation: nil }
    end

    def scaled_snapshot(recipe, entry)
      scaled = Recipes::Scale.call(recipe:, target_kcal: @target_kcal, exclude: @exclude)
      return Entries.failure(entry, :base, :invalid_target) if scaled.error == :invalid_target
      return nil unless scaled.success?

      t = scaled.totals
      { grams: scaled.lines.sum(&:grams), kcal: t.kcal, protein: t.protein, fat: t.fat, carbs: t.carbs,
        fiber: t.fiber, deviation: scaled.deviation_kcal }
    end
  end
end
