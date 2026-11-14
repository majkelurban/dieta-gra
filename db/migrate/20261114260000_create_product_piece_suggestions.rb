class CreateProductPieceSuggestions < ActiveRecord::Migration[8.1]
  def change
    create_table :product_piece_suggestions, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :product, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: true
      t.decimal :grams, precision: 8, scale: 2, null: false
      t.timestamps
      t.check_constraint "grams > 0 AND grams <= 10000", name: "product_piece_suggestions_grams_check"
    end
    add_index :product_piece_suggestions, %i[user_id product_id], unique: true
  end
end
