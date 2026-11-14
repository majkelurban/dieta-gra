# Which planned meal an item is for ("what is this for").
class ShoppingListItemSource < ApplicationRecord
  belongs_to :item, class_name: "ShoppingListItem", foreign_key: :shopping_list_item_id, inverse_of: :sources
  belongs_to :meal_plan_entry
end
