# One ingredient of the recipe that this plan entry leaves out (e.g. "no onion"). The recipe itself
# is untouched; the exclusion only changes this entry. Managed by MealPlans::ExcludeIngredient / RestoreIngredient.
class MealPlanEntryExclusion < ApplicationRecord
  belongs_to :meal_plan_entry, inverse_of: :exclusions
  belongs_to :recipe_ingredient

  validates :recipe_ingredient_id, uniqueness: { scope: :meal_plan_entry_id }
end
