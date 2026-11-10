class ProductPackage < ApplicationRecord
  belongs_to :product, inverse_of: :packages

  normalizes :name, with: ->(n) { n.squish }
  normalizes :store, with: ->(s) { s.squish.presence }

  validates :name, presence: true, uniqueness: { case_sensitive: false, scope: :product_id }
  validates :grams, numericality: { greater_than: 0, less_than_or_equal_to: 100_000 }
  validates :pieces, numericality: { only_integer: true, in: 1..10_000 }, allow_nil: true
end
