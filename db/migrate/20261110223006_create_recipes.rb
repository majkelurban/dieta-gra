class CreateRecipes < ActiveRecord::Migration[8.1]
  def change
    create_table :recipes, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :author, null: false, type: :uuid, index: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.column :name, :citext, null: false
      t.string :meal_type, null: false
      t.integer :servings, null: false, default: 1
      t.integer :prep_minutes
      t.text :source_text
      t.string :source
      t.string :quality, null: false, default: "estimate"
      t.text :notes
      t.string :visibility, null: false, default: "private"

      t.timestamps
    end

    # One recipe name per author. Also serves lookups by author alone (leading column).
    add_index :recipes, %i[author_id name], unique: true

    add_check_constraint :recipes, "btrim(name) <> '' AND char_length(name) <= 255", name: "recipes_name_check"
    add_check_constraint :recipes, "meal_type IN ('breakfast', 'lunch', 'dinner', 'snack')", name: "recipes_meal_type_check"
    add_check_constraint :recipes, "servings BETWEEN 1 AND 100", name: "recipes_servings_check"
    add_check_constraint :recipes, "prep_minutes IS NULL OR prep_minutes BETWEEN 0 AND 10000",
                         name: "recipes_prep_minutes_check"
    add_check_constraint :recipes, "source_text IS NULL OR char_length(source_text) <= 50000",
                         name: "recipes_source_text_check"
    add_check_constraint :recipes, "source IS NULL OR char_length(source) <= 255", name: "recipes_source_check"
    add_check_constraint :recipes, "quality IN ('dietitian', 'estimate')", name: "recipes_quality_check"
    add_check_constraint :recipes, "notes IS NULL OR char_length(notes) <= 20000", name: "recipes_notes_check"
    add_check_constraint :recipes, "visibility IN ('private', 'public')", name: "recipes_visibility_check"
  end
end
