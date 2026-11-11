class CreateRecipeStepsAndTags < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_steps, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :recipe, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false
      t.text :body, null: false
      t.integer :minutes
      # false for passive time such as baking or resting
      t.boolean :hands_on, null: false, default: true

      t.timestamps
    end
    add_index :recipe_steps, %i[recipe_id position], unique: true
    add_check_constraint :recipe_steps, "position BETWEEN 0 AND 999", name: "recipe_steps_position_check"
    add_check_constraint :recipe_steps, "btrim(body) <> '' AND char_length(body) <= 5000", name: "recipe_steps_body_check"
    add_check_constraint :recipe_steps, "minutes IS NULL OR minutes BETWEEN 0 AND 10000", name: "recipe_steps_minutes_check"

    create_table :recipe_tags, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :recipe, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.column :tag, :citext, null: false

      t.timestamps
    end
    add_index :recipe_tags, %i[recipe_id tag], unique: true
    # For listing recipes by tag.
    add_index :recipe_tags, :tag
    add_check_constraint :recipe_tags, "btrim(tag) <> '' AND char_length(tag) <= 50", name: "recipe_tags_tag_check"
  end
end
