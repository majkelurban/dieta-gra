class CreateShoppingLists < ActiveRecord::Migration[8.1]
  def change
    create_table :shopping_lists, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.date :from_date, null: false
      t.date :to_date, null: false
      t.string :status, null: false, default: "open"
      t.timestamps
      t.check_constraint "status IN ('open','done')", name: "shopping_lists_status_check"
      t.check_constraint "to_date >= from_date", name: "shopping_lists_range_check"
      t.check_constraint "btrim(name) <> '' AND char_length(name) <= 255", name: "shopping_lists_name_check"
    end

    create_table :shopping_list_items, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :shopping_list, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.references :product, type: :uuid, foreign_key: { on_delete: :nullify }
      t.string :name, null: false
      t.decimal :quantity, precision: 10, scale: 2
      t.string :unit, null: false, default: "g"
      t.boolean :bought, null: false, default: false
      t.boolean :manual, null: false, default: false
      t.integer :position, null: false, default: 0
      t.timestamps
      t.check_constraint "unit IN ('g','piece')", name: "shopping_list_items_unit_check"
      t.check_constraint "quantity IS NULL OR (quantity > 0 AND quantity <= 1000000)", name: "shopping_list_items_quantity_check"
      t.check_constraint "btrim(name) <> '' AND char_length(name) <= 255", name: "shopping_list_items_name_check"
    end

    create_table :shopping_list_item_sources, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :shopping_list_item, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :meal_plan_entry, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :shopping_list_item_sources, %i[shopping_list_item_id meal_plan_entry_id], unique: true, name: "index_shopping_sources_on_item_and_entry"
  end
end
