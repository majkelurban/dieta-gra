class AllowZeroBoughtQuantity < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :shopping_list_items, name: "shopping_list_items_bought_quantity_check",
      validate: true, if_exists: true
    add_check_constraint :shopping_list_items, "bought_quantity IS NULL OR bought_quantity >= 0 AND bought_quantity <= 1000000",
      name: "shopping_list_items_bought_quantity_check"
  end
end
