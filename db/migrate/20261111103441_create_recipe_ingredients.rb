class CreateRecipeIngredients < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_ingredients, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :recipe, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      # No cascade: a product used by a surviving recipe cannot be deleted. The check is deferred to
      # commit, so deleting a user who owns both the product and the recipe still works (the cascade
      # removes products before recipes, and an immediate check would fail in between).
      t.references :product, null: false, type: :uuid, foreign_key: { deferrable: :deferred }
      t.integer :position, null: false, default: 0
      t.decimal :grams, precision: 9, scale: 2, null: false
      t.text :original_text
      t.string :scale_mode, null: false, default: "linear"
      t.string :rounding, null: false, default: "none"

      t.timestamps
    end

    # A product appears once per recipe; also serves lookups by recipe (leading column).
    add_index :recipe_ingredients, %i[recipe_id product_id], unique: true

    add_check_constraint :recipe_ingredients, "position BETWEEN 0 AND 32767", name: "recipe_ingredients_position_check"
    add_check_constraint :recipe_ingredients, "grams > 0 AND grams <= 100000", name: "recipe_ingredients_grams_check"
    add_check_constraint :recipe_ingredients, "original_text IS NULL OR char_length(original_text) <= 1000",
                         name: "recipe_ingredients_original_text_check"
    add_check_constraint :recipe_ingredients, "scale_mode IN ('linear', 'fixed')", name: "recipe_ingredients_scale_mode_check"
    add_check_constraint :recipe_ingredients, "rounding IN ('none', 'whole', 'half', 'step_5g')",
                         name: "recipe_ingredients_rounding_check"
  end
end
