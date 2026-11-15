# A multi-day meal plan made by a creator: day_index 1..days_count, each with recipes in slots.
class CreatorPlan < ApplicationRecord
  VISIBILITIES = %w[private public].freeze

  belongs_to :author, class_name: "User", inverse_of: :creator_plans
  has_many :followings, class_name: "CreatorPlanFollowing", dependent: :destroy
  has_many :stats, class_name: "CreatorPlanStat", dependent: :destroy
  has_many :entries, -> { order(:day_index, :position, :id) }, class_name: "CreatorPlanEntry", dependent: :destroy, inverse_of: :creator_plan

  normalizes :name, with: ->(n) { n.squish }

  validates :name, presence: true, length: { maximum: 120 }, uniqueness: { case_sensitive: false, scope: :author_id }
  validates :description, length: { maximum: 2000 }
  validates :days_count, numericality: { only_integer: true, in: 1..28 }
  validates :kcal_base, numericality: { only_integer: true, in: 500..10_000 }, allow_nil: true
  validates :visibility, inclusion: { in: VISIBILITIES }

  scope :public_plans, -> { where(visibility: "public") }
  scope :visible_to, ->(user) { user ? public_plans.or(where(author_id: user.id)) : public_plans }

  def public? = visibility == "public"
end
