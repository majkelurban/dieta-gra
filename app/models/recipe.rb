class Recipe < ApplicationRecord
  MEAL_TYPES = %w[breakfast lunch dinner snack].freeze
  QUALITIES = %w[dietitian estimate].freeze
  VISIBILITIES = %w[private public].freeze

  belongs_to :author, class_name: "User", inverse_of: :recipes
  has_many :ingredients, -> { order(:position, :id) }, class_name: "RecipeIngredient", dependent: :destroy, inverse_of: :recipe

  has_many :steps, -> { order(:position) }, class_name: "RecipeStep", dependent: :destroy, inverse_of: :recipe
  has_many :tags, -> { order(:tag) }, class_name: "RecipeTag", dependent: :destroy, inverse_of: :recipe

  normalizes :name, with: ->(n) { n.squish }
  normalizes :source, with: ->(s) { s.squish.presence }

  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { case_sensitive: false, scope: :author_id }
  validates :meal_type, inclusion: { in: MEAL_TYPES }
  validates :batch_servings, numericality: { only_integer: true, in: 1..100 }
  validates :prep_minutes, numericality: { only_integer: true, in: 0..10_000 }, allow_nil: true
  validates :source_text, length: { maximum: 50_000 }, allow_nil: true
  validates :source, length: { maximum: 255 }, allow_nil: true
  validates :quality, inclusion: { in: QUALITIES }
  validates :notes, length: { maximum: 20_000 }, allow_nil: true
  validates :visibility, inclusion: { in: VISIBILITIES }

  scope :public_recipes, -> { where(visibility: "public") }
  # Public recipes plus the user's own (private ones are never visible to anybody else).
  # Without a user (guest) only public recipes. Controllers must apply this scope last and never OR onto it.
  scope :visible_to, ->(user) { user ? public_recipes.or(where(author_id: user.id)) : public_recipes }
end
