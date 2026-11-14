class AddExpiresOnToShoppingListItems < ActiveRecord::Migration[8.1]
  def change
    add_column :shopping_list_items, :expires_on, :date
  end
end
