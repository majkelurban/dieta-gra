module MealPlans
  # Swaps the recipe of a not yet eaten plan entry (the "replace with another" button). Day, slot,
  # position and target kcal stay. Both the entry (owned by `user`) and the recipe (visible to
  # `user`) are re-read from the database.
  class ReplaceEntry
    def self.call(...) = new(...).call

    def initialize(user:, entry:, recipe:)
      @user = user
      @entry = entry
      @recipe = recipe
    end

    def call
      found = Support.find_entry(@user, @entry)
      return Support.failure(MealPlanEntry.new, :base, :not_found) if found.nil?
      return Support.failure(found, :recipe, :required) if @recipe.nil?

      recipe = Recipe.visible_to(@user).find_by(id: @recipe.id)
      return Support.failure(found, :base, :not_visible) if recipe.nil?

      found.with_lock do
        return Support.failure(found, :base, :already_eaten) if found.eaten?

        Result.new(entry: found, success: found.update(recipe:))
      end
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(found, :base, :no_longer_exists)
    end
  end
end
