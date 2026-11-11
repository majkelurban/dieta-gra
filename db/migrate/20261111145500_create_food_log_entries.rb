class CreateFoodLogEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :food_log_entries, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      # Links are informational: the entry is a snapshot and survives deleting the recipe or product.
      t.references :recipe, type: :uuid, foreign_key: { on_delete: :nullify }
      t.references :product, type: :uuid, foreign_key: { on_delete: :nullify }
      t.date :eaten_on, null: false
      t.string :meal_type, null: false
      t.string :kind, null: false
      t.string :name, null: false
      t.decimal :grams, precision: 9, scale: 2, null: false
      t.decimal :kcal, precision: 8, scale: 1, null: false
      t.decimal :protein, precision: 8, scale: 1, null: false
      t.decimal :fat, precision: 8, scale: 1, null: false
      t.decimal :carbs, precision: 8, scale: 1, null: false
      t.decimal :fiber, precision: 8, scale: 1, null: false, default: 0

      t.timestamps
    end

    # Daily view: one user, one day.
    add_index :food_log_entries, %i[user_id eaten_on]

    add_check_constraint :food_log_entries, "meal_type IN ('breakfast', 'lunch', 'dinner', 'snack')", name: "food_log_entries_meal_type_check"
    add_check_constraint :food_log_entries, "kind IN ('recipe', 'product')", name: "food_log_entries_kind_check"
    add_check_constraint :food_log_entries, "btrim(name) <> '' AND char_length(name) <= 255", name: "food_log_entries_name_check"
    add_check_constraint :food_log_entries, "grams > 0 AND grams <= 100000", name: "food_log_entries_grams_check"
    # A recipe entry never points at a product and vice versa (the links nullify independently).
    add_check_constraint :food_log_entries,
                         "(kind = 'recipe' AND product_id IS NULL) OR (kind = 'product' AND recipe_id IS NULL)",
                         name: "food_log_entries_kind_links_check"
    %w[kcal protein fat carbs fiber].each do |col|
      add_check_constraint :food_log_entries, "#{col} >= 0 AND #{col} <= 100000", name: "food_log_entries_#{col}_check"
    end
  end
end
