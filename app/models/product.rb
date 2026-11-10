class Product < ApplicationRecord
  QUALITIES = %w[usda estimate].freeze

  # owner_user_id NULL means a global product (shared catalog); otherwise it is private to the owner.
  belongs_to :owner_user, class_name: "User", optional: true, inverse_of: :products
  belongs_to :category, class_name: "ProductCategory", inverse_of: :products

  normalizes :name, with: ->(n) { n.strip }

  validates :name, presence: true
  validates :name, uniqueness: { case_sensitive: false, scope: :owner_user_id }
  validates :kcal_100g, numericality: { in: 0..1000 }
  validates :protein_100g, :fat_100g, :carbs_100g, numericality: { in: 0..100 }
  validates :fiber_100g, numericality: { in: 0..100 }, allow_nil: true
  validates :density_g_ml, numericality: { greater_than: 0, less_than_or_equal_to: 20 }, allow_nil: true
  validates :grams_per_piece, numericality: { greater_than: 0, less_than_or_equal_to: 10_000 }, allow_nil: true
  validates :quality, inclusion: { in: QUALITIES }

  scope :global, -> { where(owner_user_id: nil) }
  scope :visible_to, ->(user) { where(owner_user_id: [ nil, user.id ]) }

  def global? = owner_user_id.nil?
end
