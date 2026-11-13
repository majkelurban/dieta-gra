class Product < ApplicationRecord
  QUALITIES = %w[usda estimate].freeze

  # owner_user_id NULL means a global product (shared catalog); otherwise it is private to the owner.
  belongs_to :owner_user, class_name: "User", optional: true, inverse_of: :products
  belongs_to :category, class_name: "ProductCategory", inverse_of: :products

  has_many :packages, class_name: "ProductPackage", dependent: :destroy, inverse_of: :product

  has_many :piece_suggestions, class_name: "ProductPieceSuggestion", dependent: :destroy, inverse_of: :product
  has_many :variants, class_name: "ProductVariant", dependent: :destroy, inverse_of: :product

  normalizes :name, with: ->(n) { n.squish }

  validates :name, presence: true, uniqueness: { case_sensitive: false, scope: :owner_user_id }
  validates :kcal_100g, numericality: { in: 0..1000 }
  validates :protein_100g, :fat_100g, :carbs_100g, numericality: { in: 0..100 }
  validates :fiber_100g, numericality: { in: 0..100 }, allow_nil: true
  validates :density_g_ml, numericality: { greater_than: 0, less_than_or_equal_to: 20 }, allow_nil: true
  validates :grams_per_piece, numericality: { greater_than: 0, less_than_or_equal_to: 10_000 }, allow_nil: true
  validates :quality, inclusion: { in: QUALITIES }
  validate :macros_fit_in_100_g
  validate :pieces_need_grams_per_piece

  scope :global, -> { where(owner_user_id: nil) }
  scope :visible_to, ->(user) { where(owner_user_id: [ nil, user.id ]) }

  def global? = owner_user_id.nil?

  private

  # Per 100 g, protein + fat + carbs cannot exceed 100 g (0.5 g tolerance for rounding of source data).
  def macros_fit_in_100_g
    return if [ protein_100g, fat_100g, carbs_100g ].any?(&:nil?)

    errors.add(:base, :macros_exceed_100_g) if protein_100g + fat_100g + carbs_100g > 100.5
  end

  # Counting in pieces needs the average weight of one piece to convert recipe amounts.
  def pieces_need_grams_per_piece
    errors.add(:counted_in_pieces, :needs_grams_per_piece) if counted_in_pieces && grams_per_piece.nil?
  end
end
