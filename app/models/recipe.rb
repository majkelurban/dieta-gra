class Recipe < ApplicationRecord
  MEAL_TYPES = %w[breakfast lunch dinner snack].freeze
  VISIBILITIES = %w[private public plan_only].freeze

  belongs_to :author, class_name: "User", inverse_of: :recipes
  has_many :ratings, class_name: "RecipeRating", dependent: :destroy, inverse_of: :recipe
  has_many :ingredients, -> { order(:position, :id) }, class_name: "RecipeIngredient", dependent: :destroy, inverse_of: :recipe

  has_many :steps, -> { order(:position) }, class_name: "RecipeStep", dependent: :destroy, inverse_of: :recipe
  has_many :tags, -> { order(:tag) }, class_name: "RecipeTag", dependent: :destroy, inverse_of: :recipe

  has_one_attached :photo do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 160, 160 ]
    attachable.variant :card, resize_to_limit: [ 960, 960 ]
  end

  normalizes :name, with: ->(n) { n.squish }
  normalizes :source, with: ->(s) { s.squish.presence }

  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { case_sensitive: false, scope: :author_id }
  before_validation :sync_meal_types

  validates :meal_type, inclusion: { in: MEAL_TYPES }
  validate :meal_types_known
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
  # "plan_only" recipes are also visible to anyone who took a creator plan containing them.
  scope :visible_to, lambda { |user|
    next public_recipes unless user

    # Only through a plan of the recipe's own author, so a recipe cannot be laundered through someone else's plan.
    in_my_plans = CreatorPlanEntry.joins(creator_plan: :followings).where(creator_plan_followings: { user_id: user.id }, creator_plans: { visibility: "public" })
                                  .where("creator_plans.author_id = recipes.author_id").select(:recipe_id)
    public_recipes.or(where(author_id: user.id)).or(where(visibility: "plan_only", id: in_my_plans))
  }

  # Used by other people (their calendar entries or a public plan)? Then it must not vanish or turn private.
  def in_use_by_others?
    MealPlanEntry.where(recipe_id: id).where.not(user_id: author_id).exists? ||
      CreatorPlanEntry.joins(:creator_plan).where(recipe_id: id, creator_plans: { visibility: "public" }).exists?
  end

  # All times of day this recipe suits (the first in day order is the main `meal_type`). Only a hint: a user can still
  # plan any recipe in any slot.
  def all_meal_types = (meal_types | [ meal_type ]).compact

  private

  # `meal_types` is the source of truth when it was changed; otherwise it follows `meal_type`.
  def sync_meal_types
    self.meal_types = Array(meal_types).compact_blank.uniq
    if meal_types_changed? && meal_types.any?
      self.meal_type = MEAL_TYPES.find { meal_types.include?(_1) } || meal_types.first
    elsif meal_type.present?
      self.meal_types |= [ meal_type ]
    end
  end

  def meal_types_known
    errors.add(:meal_types, :invalid) unless (meal_types - MEAL_TYPES).empty?
  end

  def photo_is_a_small_image
    return unless photo.attached?

    errors.add(:photo, "must be a JPEG, PNG or WebP image") unless PHOTO_TYPES.include?(photo.content_type)
    errors.add(:photo, "is too big (max 5 MB)") if photo.byte_size > MAX_PHOTO_BYTES
  end
end
