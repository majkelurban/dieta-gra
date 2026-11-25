# One eaten portion, stored as a snapshot (name and numbers), so later edits or deletion of the
# recipe or product never change history.
class FoodLogEntry < ApplicationRecord
  KINDS = %w[recipe product cheat].freeze

  belongs_to :user, inverse_of: :food_log_entries
  belongs_to :recipe, optional: true
  belongs_to :product, optional: true

  normalizes :name, with: ->(n) { n.squish }

  validates :eaten_on, presence: true
  validates :meal_type, inclusion: { in: Recipe::MEAL_TYPES }
  validates :kind, inclusion: { in: KINDS }
  validates :name, presence: true, length: { maximum: 255 }
  validates :grams, numericality: { greater_than: 0, less_than_or_equal_to: 100_000 }
  validates :kcal, :protein, :fat, :carbs, :fiber, numericality: { in: 0..100_000 }

  validate :links_match_kind

  scope :for_day, ->(date) { where(eaten_on: date) }

  private

  def links_match_kind
    errors.add(:product, :present) if kind == "recipe" && product_id
    errors.add(:recipe, :present) if kind == "product" && recipe_id
    errors.add(:product, :present) if kind == "cheat" && (recipe_id || product_id)
  end
end
