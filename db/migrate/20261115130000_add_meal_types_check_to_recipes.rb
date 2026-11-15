class AddMealTypesCheckToRecipes < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :recipes, "meal_types <@ ARRAY['breakfast','lunch','dinner','snack']::varchar[]", name: "recipes_meal_types_check"
  end
end
