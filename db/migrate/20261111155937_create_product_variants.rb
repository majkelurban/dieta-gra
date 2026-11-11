class CreateProductVariants < ActiveRecord::Migration[8.1]
  def change
    # A brand-specific version of a generic product (label data). The generic product keeps its own
    # average macros as the fallback; a variant is optional.
    create_table :product_variants, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :product, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      # NULL means global (shared catalog), otherwise private to the owner (same as products).
      t.references :owner_user, type: :uuid, index: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.column :brand, :citext, null: false
      t.column :name, :citext
      t.string :ean
      t.decimal :kcal_100g, precision: 7, scale: 2, null: false
      t.decimal :protein_100g, precision: 6, scale: 2, null: false
      t.decimal :fat_100g, precision: 6, scale: 2, null: false
      t.decimal :carbs_100g, precision: 6, scale: 2, null: false
      t.decimal :fiber_100g, precision: 6, scale: 2
      t.decimal :sugars_100g, precision: 6, scale: 2
      t.decimal :saturated_fat_100g, precision: 6, scale: 2
      t.decimal :salt_100g, precision: 6, scale: 2
      t.string :quality, null: false, default: "label"

      t.timestamps
    end

    # One variant per (product, brand, name) within the global catalog or within one owner.
    add_index :product_variants, "product_id, brand, COALESCE(name, '')", unique: true,
              where: "owner_user_id IS NULL", name: "index_product_variants_on_global_identity"
    # Leading owner_user_id also serves the FK cascade lookups by owner.
    add_index :product_variants, "owner_user_id, product_id, brand, COALESCE(name, '')", unique: true,
              where: "owner_user_id IS NOT NULL", name: "index_product_variants_on_owner_identity"
    add_index :product_variants, :ean, unique: true, where: "ean IS NOT NULL AND owner_user_id IS NULL",
              name: "index_product_variants_on_global_ean"
    add_index :product_variants, %i[owner_user_id ean], unique: true,
              where: "ean IS NOT NULL AND owner_user_id IS NOT NULL", name: "index_product_variants_on_owner_ean"
    add_index :product_variants, :product_id

    c = ->(name, sql) { add_check_constraint :product_variants, sql, name: "product_variants_#{name}_check" }
    c.("brand", "btrim(brand) <> '' AND char_length(brand) <= 255")
    c.("name", "name IS NULL OR btrim(name) <> '' AND char_length(name) <= 255")
    c.("ean", "ean IS NULL OR ean ~ '^[0-9]{8,14}$'")
    c.("kcal_100g", "kcal_100g BETWEEN 0 AND 1000")
    %w[protein_100g fat_100g carbs_100g].each { |col| c.(col, "#{col} BETWEEN 0 AND 100") }
    %w[fiber_100g sugars_100g saturated_fat_100g salt_100g].each { |col| c.(col, "#{col} IS NULL OR #{col} BETWEEN 0 AND 100") }
    c.("quality", "quality IN ('label', 'estimate')")

    # Packages hang on a product or on one of its variants (e.g. 150 g and 450 g skyr of one brand).
    add_reference :product_packages, :variant, type: :uuid, index: false,
                  foreign_key: { to_table: :product_variants, on_delete: :cascade }
    remove_index :product_packages, %i[product_id name], unique: true, name: "index_product_packages_on_product_id_and_name"
    add_index :product_packages, %i[product_id name], unique: true, where: "variant_id IS NULL",
              name: "index_product_packages_on_product_and_name"
    add_index :product_packages, %i[variant_id name], unique: true, where: "variant_id IS NOT NULL",
              name: "index_product_packages_on_variant_and_name"
    add_index :product_packages, :product_id
  end
end
