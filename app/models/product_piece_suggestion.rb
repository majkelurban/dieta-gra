# One user's piece weight for a global product. Applies to that user only until moderated in Studio.
class ProductPieceSuggestion < ApplicationRecord
  belongs_to :user, inverse_of: :product_piece_suggestions
  belongs_to :product, inverse_of: :piece_suggestions

  validates :grams, numericality: { greater_than: 0, less_than_or_equal_to: 10_000 }
  validates :product_id, uniqueness: { scope: :user_id }
end
