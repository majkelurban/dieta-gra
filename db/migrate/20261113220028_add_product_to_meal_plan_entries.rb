class AddProductToMealPlanEntries < ActiveRecord::Migration[8.1]
  def up
    # A plan entry is now EITHER a recipe OR a product amount (e.g. "2 eggs tomorrow for breakfast").
    add_reference :meal_plan_entries, :product, type: :uuid, foreign_key: { on_delete: :cascade }
    add_column :meal_plan_entries, :grams, :decimal, precision: 8, scale: 2
    change_column_null :meal_plan_entries, :recipe_id, true

    add_check_constraint :meal_plan_entries, "(recipe_id IS NULL) <> (product_id IS NULL)", name: "meal_plan_entries_recipe_or_product_check"
    add_check_constraint :meal_plan_entries, "(product_id IS NULL AND grams IS NULL) OR (product_id IS NOT NULL AND grams IS NOT NULL AND grams > 0 AND grams <= 100000)", name: "meal_plan_entries_grams_check"
    add_check_constraint :meal_plan_entries, "product_id IS NULL OR target_kcal IS NULL", name: "meal_plan_entries_product_target_check"
  end

  def down
    remove_check_constraint :meal_plan_entries, name: "meal_plan_entries_product_target_check"
    remove_check_constraint :meal_plan_entries, name: "meal_plan_entries_grams_check"
    remove_check_constraint :meal_plan_entries, name: "meal_plan_entries_recipe_or_product_check"
    # Product entries cannot exist without the column: they are dropped so recipe_id can be NOT NULL again.
    execute "DELETE FROM meal_plan_entries WHERE recipe_id IS NULL"
    change_column_null :meal_plan_entries, :recipe_id, false
    remove_column :meal_plan_entries, :grams
    remove_reference :meal_plan_entries, :product, type: :uuid, foreign_key: { on_delete: :cascade }
  end
end
