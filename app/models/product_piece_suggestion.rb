class ProductPieceSuggestion < ApplicationRecord
  belongs_to :user
  belongs_to :product

  validates :grams, numericality: { greater_than: 0, less_than_or_equal_to: 10_000 }
end
