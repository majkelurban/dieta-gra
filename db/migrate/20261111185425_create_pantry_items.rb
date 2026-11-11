class CreatePantryItems < ActiveRecord::Migration[8.1]
  def change
    # What a user has at home: one row per product. `quantity` is in `unit` (g, or piece for products
    # counted in pieces such as eggs); the unit is taken from the product when the row is created.
    create_table :pantry_items, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :product, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.decimal :quantity, precision: 10, scale: 2, null: false, default: 0
      t.string :unit, null: false
      t.date :expires_on
      t.string :note

      t.timestamps
    end

    # One row per product and user; also serves lookups by user alone.
    add_index :pantry_items, %i[user_id product_id], unique: true
    # Products are deleted rarely, but the cascade needs this to stay cheap.
    add_index :pantry_items, :product_id

    add_check_constraint :pantry_items, "unit IN ('g', 'piece')", name: "pantry_items_unit_check"
    add_check_constraint :pantry_items, "quantity >= 0 AND quantity <= 1000000", name: "pantry_items_quantity_check"
    add_check_constraint :pantry_items, "note IS NULL OR char_length(note) <= 500", name: "pantry_items_note_check"
  end
end
