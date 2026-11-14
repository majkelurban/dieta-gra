# What a user has at home. One row (batch) per user, product and expiry date (no date is its own batch); `quantity` is in `unit` (set from the product when the row is created and never changed):
# grams, or pieces for products counted in pieces (eggs). Business rules live in Pantry:: services.
class PantryItem < ApplicationRecord
  UNITS = %w[g piece].freeze
  MAX_QUANTITY = 1_000_000

  belongs_to :user, inverse_of: :pantry_items
  belongs_to :product
  has_many :allocations, class_name: "PantryAllocation", inverse_of: :pantry_item

  normalizes :note, with: ->(n) { n.squish.presence }

  validates :unit, inclusion: { in: UNITS }
  validates :quantity, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_QUANTITY }
  validates :note, length: { maximum: 500 }, allow_nil: true
  validates :product_id, uniqueness: { scope: %i[user_id expires_on] }
  # Only on create: the row's own unit stays authoritative if the product's flag changes later.
  validate :unit_matches_product, on: :create

  def pieces? = unit == "piece"

  # What is reserved for planned meals, and what is left to reserve (never below zero).
  def allocated_quantity = allocations.joins(:meal_plan_entry).merge(MealPlanEntry.uneaten).sum(:quantity)
  def free_quantity = [ quantity - allocated_quantity, 0 ].max

  private

  def unit_matches_product
    return unless product

    expected = product.counted_in_pieces ? "piece" : "g"
    errors.add(:unit, :wrong_for_product) if unit.present? && unit != expected
  end
end
