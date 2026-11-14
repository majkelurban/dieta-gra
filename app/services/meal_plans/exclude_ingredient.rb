module MealPlans
  # Leaves ONE ingredient out of ONE not yet eaten recipe entry ("no onion"), or puts it back
  # (`restore: true`). The recipe in the catalogue is untouched. The rest of the meal is NOT
  # rescaled to make up for the energy: the meal and the day total simply get smaller. The entry's
  # pantry reservations are dropped and made again for its day (today and later), because the meal
  # now needs other amounts.
  #
  # The ingredient must belong to the entry's recipe. The last remaining ingredient cannot be left
  # out (:last_ingredient), and neither can one whose removal leaves nothing to calculate
  # (:cannot_calculate). Repeating an action is harmless (nothing changes, still a success).
  #
  # Returns a MealPlans::Result with `entry`. Failures: unknown entry (:not_found), a product
  # entry (:not_a_recipe), an eaten entry (:already_eaten), an ingredient of another recipe
  # (:invalid_ingredient), :last_ingredient, :cannot_calculate.
  class ExcludeIngredient
    def self.call(...) = new(...).call

    def initialize(user:, entry:, ingredient_id:, restore: false)
      @user = user
      @entry = entry
      @ingredient_id = ingredient_id.to_s
      @restore = restore
    end

    def call
      return Support.failure(MealPlanEntry.new, :base, :not_found) if @user.nil? || @entry.nil?

      ActiveRecord::Base.transaction(requires_new: true) do
        Pantry::Support.lock_items(@user).pluck(:id)
        change
      end
    end

    private

    def change
      Support.with_locked_entry(@user, @entry) do |found|
        next Support.failure(found, :base, :not_a_recipe) if found.product?
        next Support.failure(found, :base, :already_eaten) if found.eaten?

        recipe = Recipe.includes(ingredients: :product).find_by(id: found.recipe_id)
        ingredient = recipe&.ingredients&.find { _1.id == @ingredient_id }
        next Support.failure(found, :base, :invalid_ingredient) if ingredient.nil?

        excluded = found.exclusions.pluck(:recipe_ingredient_id)
        wanted = @restore ? excluded - [ ingredient.id ] : (excluded | [ ingredient.id ])
        next Result.new(entry: found, success: true) if wanted.sort == excluded.sort
        next Support.failure(found, :base, :last_ingredient) if (recipe.ingredients.map(&:id) - wanted).empty?
        next Support.failure(found, :base, :cannot_calculate) unless calculable?(recipe, found, wanted)

        apply(found, ingredient, wanted)
      end
    end

    def calculable?(recipe, found, wanted)
      if found.target_kcal
        Recipes::Scale.call(recipe:, target_kcal: found.target_kcal, exclude: wanted).success?
      else
        Recipes::KcalVariants.call(recipe:, exclude: wanted).variants.any?(&:base?)
      end
    end

    def apply(found, ingredient, wanted)
      PantryAllocation.where(meal_plan_entry_id: found.id).delete_all
      if @restore
        found.exclusions.where(recipe_ingredient_id: ingredient.id).delete_all
      else
        found.exclusions.create!(recipe_ingredient_id: ingredient.id)
      end
      found.exclusions.reset
      if found.planned_on >= FoodLog::Entries.today_for(@user)
        allocated = Pantry::Allocate.call(user: @user, from: found.planned_on, to: found.planned_on)
        return Support.failure(found, :base, :cannot_calculate) unless allocated.success?
      end
      Result.new(entry: found, success: true)
    end
  end
end
