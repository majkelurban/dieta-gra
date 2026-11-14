module MealPlans
  # Swaps the recipe of a not yet eaten plan entry (the "replace with another" button). Day, slot,
  # position and target kcal stay on purpose (the target applies to the new recipe's portion).
  # Both the entry (owned by `user`) and the recipe (visible to `user`) are re-read from the
  # database, the entry under a row lock. The entry's pantry reservations are dropped (they were
  # for the old recipe); nothing is reserved again until Pantry::Allocate runs.
  class ReplaceEntry
    def self.call(...) = new(...).call

    def initialize(user:, entry:, recipe:)
      @user = user
      @entry = entry
      @recipe = recipe
    end

    def call
      Support.with_locked_entry(@user, @entry) do |found|
        next Support.failure(found, :recipe, :required) if @recipe.nil?
        next Support.failure(found, :base, :already_eaten) if found.eaten?
        next Support.failure(found, :base, :product_entry) if found.product?

        recipe = Recipe.visible_to(@user).find_by(id: @recipe.id)
        next Support.failure(found, :base, :not_visible) if recipe.nil?

        saved = found.update(recipe:)
        # The old reservations were for the old recipe; "Generate" in the pantry makes new ones.
        if saved && found.saved_change_to_recipe_id?
          PantryAllocation.where(meal_plan_entry_id: found.id).delete_all
          found.exclusions.delete_all
        end
        Result.new(entry: found, success: saved)
      end
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(MealPlanEntry.new, :base, :no_longer_exists)
    end
  end
end
