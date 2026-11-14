class CreateMealPlanEntryExclusions < ActiveRecord::Migration[8.1]
  def change
    create_table :meal_plan_entry_exclusions, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :meal_plan_entry, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :recipe_ingredient, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :meal_plan_entry_exclusions, %i[meal_plan_entry_id recipe_ingredient_id], unique: true, name: "index_entry_exclusions_on_entry_and_ingredient"
  end
end
