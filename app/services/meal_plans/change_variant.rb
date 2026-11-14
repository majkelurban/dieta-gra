module MealPlans
  # Changes the kcal variant of ONE not yet eaten recipe entry (from its meal view). `target_kcal`
  # must be one of the ready-made values of Recipes::KcalVariants for that recipe, or nil for "as in
  # the recipe". Anything else is refused, so nobody types a number. (MealPlans::Adjust works on a
  # date range and would touch the other entries of the slot, so it is not used here.)
  # The entry's pantry reservations are dropped and made again for its day (today and later), like
  # in UnmarkEaten, because the meal now needs other amounts.
  #
  # Returns a MealPlans::Result with `entry`. Failures: unknown entry (:not_found), a product entry
  # (:not_a_recipe), an eaten entry (:already_eaten), a target that is not offered (:invalid_target)
  # and a recipe that cannot be calculated (:cannot_calculate).
  class ChangeVariant
    def self.call(...) = new(...).call

    def initialize(user:, entry:, target_kcal:)
      @user = user
      @entry = entry
      @target_kcal = target_kcal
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
        variants = recipe ? Recipes::KcalVariants.call(recipe:, exclude: found.excluded_ingredient_ids).variants : []
        next Support.failure(found, :base, :cannot_calculate) if variants.empty?

        variant = variants.find { _1.target_kcal == target } if valid_input?
        next Support.failure(found, :base, :invalid_target) if variant.nil?

        PantryAllocation.where(meal_plan_entry_id: found.id).delete_all
        found.update!(target_kcal: variant.target_kcal)
        if found.planned_on >= FoodLog::Entries.today_for(@user)
          allocated = Pantry::Allocate.call(user: @user, from: found.planned_on, to: found.planned_on)
          next Support.failure(found, :base, :cannot_calculate) unless allocated.success?
        end
        Result.new(entry: found, success: true)
      end
    end

    # nil (as in the recipe) or a finite number; compared with the offered targets as BigDecimal.
    def valid_input?
      @target_kcal.nil? || @target_kcal.is_a?(Integer) || @target_kcal.is_a?(BigDecimal) || (@target_kcal.is_a?(Float) && @target_kcal.finite?)
    end

    def target
      @target_kcal&.to_d
    end
  end
end
