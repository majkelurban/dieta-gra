class AddStockedToShoppingListItems < ActiveRecord::Migration[8.1]
  def change
    add_column :shopping_list_items, :stocked_quantity, :decimal, precision: 10, scale: 2, null: false, default: 0
    add_column :shopping_list_items, :stocked_expires_on, :date
  end
end
