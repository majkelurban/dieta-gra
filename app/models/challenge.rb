# A creator's challenge: eat `metric` at least/at most `threshold` on `days_required` days within [starts_on, ends_on].
class Challenge < ApplicationRecord
  METRICS = %w[kcal protein fat carbs fiber].freeze
  COMPARATORS = %w[min max].freeze

  belongs_to :author, class_name: "User", inverse_of: :challenges
  has_many :participations, class_name: "ChallengeParticipation", dependent: :destroy, inverse_of: :challenge

  normalizes :name, with: ->(n) { n.squish }

  validates :name, presence: true, length: { maximum: 120 }, uniqueness: { case_sensitive: false, scope: :author_id }
  validates :description, length: { maximum: 2000 }
  validates :visibility, inclusion: { in: %w[private public] }
  validates :starts_on, :ends_on, presence: true
  validate :rules_valid
  validate :ends_after_start

  scope :public_challenges, -> { where(visibility: "public") }
  scope :visible_to, ->(user) { user ? public_challenges.or(where(author_id: user.id)) : public_challenges }

  def public? = visibility == "public"
  def metric = rules["metric"]
  def comparator = rules["comparator"]
  def threshold = rules["threshold"].to_d
  def days_required = rules["days_required"].to_i

  private

  def rules_valid
    r = rules.is_a?(Hash) ? rules : {}
    errors.add(:rules, :invalid) unless METRICS.include?(r["metric"]) && COMPARATORS.include?(r["comparator"])
    errors.add(:rules, :invalid) unless r["threshold"].is_a?(Numeric) && r["threshold"].between?(0, 100_000)
    errors.add(:rules, :invalid) unless r["days_required"].is_a?(Integer) && r["days_required"].between?(1, 366)
    errors.add(:rules, :invalid) if starts_on && ends_on && r["days_required"].is_a?(Integer) && r["days_required"] > (ends_on - starts_on).to_i + 1
  end

  def ends_after_start
    errors.add(:ends_on, :invalid) if starts_on && ends_on && ends_on < starts_on
  end
end
