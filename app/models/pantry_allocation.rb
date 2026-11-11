# A reservation of a pantry row for one planned meal, in the row's unit. Created and removed by
# Pantry:: services; nothing is deducted from the pantry until the meal is eaten.
class PantryAllocation < ApplicationRecord
  belongs_to :pantry_item, inverse_of: :allocations
  belongs_to :meal_plan_entry, inverse_of: :pantry_allocations

  validates :quantity, numericality: { greater_than: 0, less_than_or_equal_to: PantryItem::MAX_QUANTITY }
  validates :pantry_item_id, uniqueness: { scope: :meal_plan_entry_id }
  validate :same_owner

  private

  def same_owner
    return unless pantry_item && meal_plan_entry

    errors.add(:base, :different_owner) if pantry_item.user_id != meal_plan_entry.user_id
  end
end
