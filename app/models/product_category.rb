class ProductCategory < ApplicationRecord
  has_many :products, foreign_key: :category_id, inverse_of: :category, dependent: :restrict_with_error

  normalizes :name, with: ->(n) { n.squish }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :position, numericality: { only_integer: true, in: 0..32_767 }
end
