class ProductPackage < ApplicationRecord
  belongs_to :product, inverse_of: :packages
  belongs_to :variant, class_name: "ProductVariant", optional: true, inverse_of: :packages

  normalizes :name, with: ->(n) { n.squish }
  normalizes :store, with: ->(s) { s.squish.presence }

  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { case_sensitive: false, scope: %i[product_id variant_id] }
  validates :store, length: { maximum: 255 }, allow_nil: true
  validates :grams, numericality: { greater_than: 0, less_than_or_equal_to: 100_000 }
  validates :pieces, numericality: { only_integer: true, in: 1..10_000 }, allow_nil: true
  validate :variant_belongs_to_product

  private

  def variant_belongs_to_product
    errors.add(:variant, :invalid) if variant && variant.product_id != product_id
  end
end
