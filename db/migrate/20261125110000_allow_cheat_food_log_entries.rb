class AllowCheatFoodLogEntries < ActiveRecord::Migration[8.1]
  # A cheat meal is a diary entry with kind "cheat": no recipe, no product, the user eats what they want.
  def up
    remove_check_constraint :food_log_entries, name: "food_log_entries_kind_check"
    remove_check_constraint :food_log_entries, name: "food_log_entries_kind_links_check"
    add_check_constraint :food_log_entries, "kind IN ('recipe', 'product', 'cheat')", name: "food_log_entries_kind_check"
    add_check_constraint :food_log_entries,
                         "(kind = 'recipe' AND product_id IS NULL) OR (kind = 'product' AND recipe_id IS NULL) OR (kind = 'cheat' AND recipe_id IS NULL AND product_id IS NULL)",
                         name: "food_log_entries_kind_links_check"
  end

  # Down deletes the cheat entries (they cannot exist under the old constraints).
  def down
    execute "DELETE FROM food_log_entries WHERE kind = 'cheat'"
    remove_check_constraint :food_log_entries, name: "food_log_entries_kind_check"
    remove_check_constraint :food_log_entries, name: "food_log_entries_kind_links_check"
    add_check_constraint :food_log_entries, "kind IN ('recipe', 'product')", name: "food_log_entries_kind_check"
    add_check_constraint :food_log_entries, "(kind = 'recipe' AND product_id IS NULL) OR (kind = 'product' AND recipe_id IS NULL)", name: "food_log_entries_kind_links_check"
  end
end
