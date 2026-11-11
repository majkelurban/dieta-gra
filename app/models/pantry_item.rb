# What a user has at home. One row per user and product; `quantity` is in `unit`:
# grams, or pieces for products counted in pieces (eggs). Business rules live in Pantry:: services.
class PantryItem < ApplicationRecord
  UNITS = %w[g piece].freeze
  MAX_QUANTITY = 1_000_000

  belongs_to :user, inverse_of: :pantry_items
  belongs_to :product

  normalizes :note, with: ->(n) { n.squish.presence }

  validates :unit, inclusion: { in: UNITS }
  validates :quantity, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_QUANTITY }
  validates :note, length: { maximum: 500 }, allow_nil: true
  validates :product_id, uniqueness: { scope: :user_id }
  validate :unit_matches_product

  def pieces? = unit == "piece"

  private

  def unit_matches_product
    return unless product

    expected = product.counted_in_pieces ? "piece" : "g"
    errors.add(:unit, :wrong_for_product) if unit.present? && unit != expected
  end
end
