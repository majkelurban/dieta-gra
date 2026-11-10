class CreateProducts < ActiveRecord::Migration[8.1]
  def change
    create_table :products, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :owner_user, null: true, type: :uuid, index: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :category, null: false, type: :uuid, foreign_key: { to_table: :product_categories }
      t.column :name, :citext, null: false
      t.decimal :kcal_100g, precision: 7, scale: 2, null: false
      t.decimal :protein_100g, precision: 6, scale: 2, null: false
      t.decimal :fat_100g, precision: 6, scale: 2, null: false
      t.decimal :carbs_100g, precision: 6, scale: 2, null: false
      t.decimal :fiber_100g, precision: 6, scale: 2
      t.decimal :density_g_ml, precision: 6, scale: 3
      t.decimal :grams_per_piece, precision: 8, scale: 2
      t.string :source
      t.string :quality, null: false, default: "estimate"

      t.timestamps
    end

    # name is citext, so these indexes are already case-insensitive and serve plain `name = ...` lookups.
    # The per-owner index also covers lookups by owner_user_id alone (FK cascade, "my products").
    add_index :products, :name, unique: true, where: "owner_user_id IS NULL", name: "index_products_on_global_name"
    add_index :products, %i[owner_user_id name], unique: true, where: "owner_user_id IS NOT NULL",
                                                 name: "index_products_on_owner_and_name"

    add_check_constraint :products, "kcal_100g BETWEEN 0 AND 1000", name: "products_kcal_100g_check"
    add_check_constraint :products, "protein_100g BETWEEN 0 AND 100", name: "products_protein_100g_check"
    add_check_constraint :products, "fat_100g BETWEEN 0 AND 100", name: "products_fat_100g_check"
    add_check_constraint :products, "carbs_100g BETWEEN 0 AND 100", name: "products_carbs_100g_check"
    add_check_constraint :products, "fiber_100g IS NULL OR fiber_100g BETWEEN 0 AND 100",
                         name: "products_fiber_100g_check"
    add_check_constraint :products, "density_g_ml IS NULL OR (density_g_ml > 0 AND density_g_ml <= 20)",
                         name: "products_density_g_ml_check"
    add_check_constraint :products, "grams_per_piece IS NULL OR (grams_per_piece > 0 AND grams_per_piece <= 10000)",
                         name: "products_grams_per_piece_check"
    add_check_constraint :products, "quality IN ('usda', 'estimate')", name: "products_quality_check"
  end
end
