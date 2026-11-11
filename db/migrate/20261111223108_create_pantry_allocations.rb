class CreatePantryAllocations < ActiveRecord::Migration[8.1]
  def change
    # A reservation: this much of a pantry row is set aside for one planned meal. Nothing is taken
    # from the pantry yet (that happens when the meal is eaten). Free stock = quantity - reservations.
    create_table :pantry_allocations, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :pantry_item, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :meal_plan_entry, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      # In the unit of the pantry row (grams or pieces).
      t.decimal :quantity, precision: 10, scale: 2, null: false

      t.timestamps
    end

    # One reservation per meal and pantry row; also serves lookups by meal alone.
    add_index :pantry_allocations, %i[meal_plan_entry_id pantry_item_id], unique: true, name: "index_pantry_allocations_on_entry_and_item"
    # "Which meals use this product" and the free-stock sum.
    add_index :pantry_allocations, :pantry_item_id

    add_check_constraint :pantry_allocations, "quantity > 0 AND quantity <= 1000000", name: "pantry_allocations_quantity_check"
  end
end
