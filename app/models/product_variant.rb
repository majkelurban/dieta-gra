# A brand-specific version of a product with label data. Optional: the generic product keeps its
# own average macros. owner_user_id NULL means global, otherwise private to the owner.
class ProductVariant < ApplicationRecord
  QUALITIES = %w[label estimate].freeze

  belongs_to :product, inverse_of: :variants
  belongs_to :owner_user, class_name: "User", optional: true, inverse_of: :product_variants
  has_many :packages, class_name: "ProductPackage", foreign_key: :variant_id, dependent: :destroy, inverse_of: :variant

  normalizes :brand, with: ->(b) { b.squish }
  normalizes :name, with: ->(n) { n.squish.presence }
  normalizes :ean, with: ->(e) { e.gsub(/\s/, "").presence }

  validates :brand, presence: true, length: { maximum: 255 }
  validates :name, length: { maximum: 255 }, allow_nil: true
  validates :ean, format: { with: /\A[0-9]{8,14}\z/ }, allow_nil: true
  validates :kcal_100g, numericality: { in: 0..1000 }
  validates :protein_100g, :fat_100g, :carbs_100g, numericality: { in: 0..100 }
  validates :fiber_100g, :sugars_100g, :saturated_fat_100g, :salt_100g, numericality: { in: 0..100 }, allow_nil: true
  validates :quality, inclusion: { in: QUALITIES }
  validate :macros_fit_in_100_g
  validate :identity_unique
  validate :ean_unique

  scope :global, -> { where(owner_user_id: nil) }
  scope :visible_to, ->(user) { where(owner_user_id: [ nil, user.id ]) }

  def global? = owner_user_id.nil?

  private

  # EAN is unique in the global catalog and within one owner.
  def ean_unique
    return if ean.nil?

    scope = self.class.where(ean:, owner_user_id:)
    scope = scope.where.not(id:) if persisted?
    errors.add(:ean, :taken) if scope.exists?
  end

  # Same (product, brand, name) within the global catalog or within one owner (brand/name are citext).
  def identity_unique
    return if product_id.nil? || brand.blank?

    scope = self.class.where(product_id:, owner_user_id:, brand:).where(name.nil? ? "name IS NULL" : { name: })
    scope = scope.where.not(id:) if persisted?
    errors.add(:brand, :taken) if scope.exists?
  end

  def macros_fit_in_100_g
    return if [ protein_100g, fat_100g, carbs_100g ].any?(&:nil?)

    errors.add(:base, :macros_exceed_100_g) if protein_100g + fat_100g + carbs_100g > 100.5
  end
end
