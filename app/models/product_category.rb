class ProductCategory < ApplicationRecord
  has_many :products, foreign_key: :category_id, inverse_of: :category, dependent: :restrict_with_error

  normalizes :name, with: ->(n) { n.strip }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
