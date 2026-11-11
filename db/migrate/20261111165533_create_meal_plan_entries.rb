class CreateMealPlanEntries < ActiveRecord::Migration[8.1]
  def change
    # One planned meal: a recipe on a day in a slot. A slot can hold many entries. No snapshot: a plan
    # is an intention, history lives in the food log (food_log_entry_id is set once the meal is eaten).
    create_table :meal_plan_entries, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :recipe, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.references :food_log_entry, type: :uuid, index: false, foreign_key: { on_delete: :nullify }
      t.date :planned_on, null: false
      t.string :meal_type, null: false
      t.integer :position, null: false, default: 0
      t.string :source, null: false, default: "manual"
      # Energy of one portion this entry is calculated to (NULL = recipe in its own grams).
      t.decimal :target_kcal, precision: 8, scale: 1

      t.timestamps
    end

    # Day view; also serves lookups by user alone.
    add_index :meal_plan_entries, %i[user_id planned_on]
    # A food log entry belongs to at most one plan entry.
    add_index :meal_plan_entries, :food_log_entry_id, unique: true, where: "food_log_entry_id IS NOT NULL"

    add_check_constraint :meal_plan_entries, "meal_type IN ('breakfast', 'lunch', 'dinner', 'snack')", name: "meal_plan_entries_meal_type_check"
    add_check_constraint :meal_plan_entries, "source IN ('manual', 'creator_plan', 'auto')", name: "meal_plan_entries_source_check"
    add_check_constraint :meal_plan_entries, "position BETWEEN 0 AND 32767", name: "meal_plan_entries_position_check"
    add_check_constraint :meal_plan_entries, "target_kcal IS NULL OR (target_kcal > 0 AND target_kcal <= 100000)", name: "meal_plan_entries_target_kcal_check"
  end
end
