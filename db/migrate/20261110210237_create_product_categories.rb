class CreateProductCategories < ActiveRecord::Migration[8.1]
  def change
    create_table :product_categories, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.column :name, :citext, null: false
      t.integer :position, null: false, default: 0

      t.timestamps
    end
    add_index :product_categories, :name, unique: true
  end
end
