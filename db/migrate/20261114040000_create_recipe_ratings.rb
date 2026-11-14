class CreateRecipeRatings < ActiveRecord::Migration[8.1]
  def change
    create_table :recipe_ratings, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :recipe, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.integer :score, limit: 2, null: false
      t.string :note, limit: 200
      t.timestamps
    end
    add_index :recipe_ratings, %i[user_id recipe_id], unique: true
    add_check_constraint :recipe_ratings, "score BETWEEN -1 AND 1", name: "recipe_ratings_score_check"
  end
end
