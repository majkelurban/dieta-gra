# One line of a recipe, in grams for the recipe's base calorie level. Other calorie levels
# are computed on the fly by Recipes::Scale, never stored.
class RecipeIngredient < ApplicationRecord
  SCALE_MODES = %w[linear fixed].freeze
  # none: exact grams; whole: whole pieces (min 1); half: halves of a piece (min 0.5); step_5g: multiples of 5 g.
  ROUNDINGS = %w[none whole half step_5g].freeze
  PIECE_ROUNDINGS = %w[whole half].freeze

  belongs_to :recipe, inverse_of: :ingredients
  belongs_to :product

  normalizes :original_text, with: ->(s) { s.squish.presence }

  validates :grams, numericality: { greater_than: 0, less_than_or_equal_to: 100_000 }
  validates :position, numericality: { only_integer: true, in: 0..32_767 }
  validates :original_text, length: { maximum: 1000 }, allow_nil: true
  validates :scale_mode, inclusion: { in: SCALE_MODES }
  validates :rounding, inclusion: { in: ROUNDINGS }
  validates :product_id, uniqueness: { scope: :recipe_id }
  validate :piece_rounding_needs_piece_weight

  private

  def piece_rounding_needs_piece_weight
    return unless PIECE_ROUNDINGS.include?(rounding) && product && product.grams_per_piece.nil?

    errors.add(:rounding, :needs_piece_weight)
  end
end
