class Recipe < ApplicationRecord
  MEAL_TYPES = %w[breakfast lunch dinner snack].freeze
  VISIBILITIES = %w[private public].freeze

  belongs_to :author, class_name: "User", inverse_of: :recipes
  has_many :ratings, class_name: "RecipeRating", dependent: :destroy, inverse_of: :recipe
  has_many :ingredients, -> { order(:position, :id) }, class_name: "RecipeIngredient", dependent: :destroy, inverse_of: :recipe

  has_many :steps, -> { order(:position) }, class_name: "RecipeStep", dependent: :destroy, inverse_of: :recipe
  has_many :tags, -> { order(:tag) }, class_name: "RecipeTag", dependent: :destroy, inverse_of: :recipe

  has_one_attached :photo

  normalizes :name, with: ->(n) { n.squish }
  normalizes :source, with: ->(s) { s.squish.presence }

  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { case_sensitive: false, scope: :author_id }
  validates :meal_type, inclusion: { in: MEAL_TYPES }
  validates :batch_servings, numericality: { only_integer: true, in: 1..100 }
  validates :prep_minutes, numericality: { only_integer: true, in: 0..10_000 }, allow_nil: true
  validates :source_text, length: { maximum: 50_000 }, allow_nil: true
  validates :source, length: { maximum: 255 }, allow_nil: true
  validates :notes, length: { maximum: 20_000 }, allow_nil: true
  validates :visibility, inclusion: { in: VISIBILITIES }
  validate :photo_is_a_small_image

  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PHOTO_BYTES = 5.megabytes

  scope :public_recipes, -> { where(visibility: "public") }
  # Public recipes plus the user's own (private ones are never visible to anybody else).
  # Without a user (guest) only public recipes. Controllers must apply this scope last and never OR onto it.
  scope :visible_to, ->(user) { user ? public_recipes.or(where(author_id: user.id)) : public_recipes }

  private

  def photo_is_a_small_image
    return unless photo.attached?

    errors.add(:photo, "must be a JPEG, PNG or WebP image") unless PHOTO_TYPES.include?(photo.content_type)
    errors.add(:photo, "is too big (max 5 MB)") if photo.byte_size > MAX_PHOTO_BYTES
  end
end
