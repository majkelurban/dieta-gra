class CreateProductPieceSuggestions < ActiveRecord::Migration[8.1]
  def change
    # A user's piece weight for a global product: used for that user right away, reviewed in Studio later.
    create_table :product_piece_suggestions, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.references :product, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.decimal :grams, precision: 8, scale: 2, null: false
      t.timestamps
    end
    add_index :product_piece_suggestions, %i[user_id product_id], unique: true
    add_check_constraint :product_piece_suggestions, "grams > 0 AND grams <= 10000", name: "product_piece_suggestions_grams_check"
  end
end
