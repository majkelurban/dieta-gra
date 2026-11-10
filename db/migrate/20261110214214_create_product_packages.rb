class CreateProductPackages < ActiveRecord::Migration[8.1]
  def change
    create_table :product_packages, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :product, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.column :name, :citext, null: false
      t.decimal :grams, precision: 9, scale: 2, null: false
      t.integer :pieces
      t.string :store

      t.timestamps
    end

    # Also serves lookups by product_id alone (leading column).
    add_index :product_packages, %i[product_id name], unique: true

    add_check_constraint :product_packages, "grams > 0 AND grams <= 100000", name: "product_packages_grams_check"
    add_check_constraint :product_packages, "pieces IS NULL OR pieces BETWEEN 1 AND 10000",
                         name: "product_packages_pieces_check"
    add_check_constraint :product_packages, "btrim(name) <> '' AND char_length(name) <= 255",
                         name: "product_packages_name_check"
    add_check_constraint :product_packages, "store IS NULL OR char_length(store) <= 255",
                         name: "product_packages_store_check"
  end
end
