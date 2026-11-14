# A product can sit in the pantry in several batches, one per expiry date (no date = one more batch).
class PantryBatchesByExpiry < ActiveRecord::Migration[8.1]
  def change
    remove_index :pantry_items, %i[user_id product_id], unique: true, name: "index_pantry_items_on_user_id_and_product_id"
    add_index :pantry_items, %i[user_id product_id], name: "index_pantry_items_on_user_id_and_product_id"
    add_index :pantry_items, %i[user_id product_id expires_on], unique: true, nulls_not_distinct: true, name: "index_pantry_items_on_user_product_expiry"
  end
end
