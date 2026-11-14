# An exercise in the catalogue. owner_user_id NULL = global (seeded, has a slug used for translations); otherwise private.
class Exercise < ApplicationRecord
  MUSCLE_GROUPS = %w[chest back legs shoulders arms core cardio full_body].freeze
  KINDS = %w[reps time distance].freeze

  belongs_to :owner_user, class_name: "User", optional: true, inverse_of: :exercises

  normalizes :name, with: ->(n) { n.squish }
  normalizes :equipment, with: ->(e) { e.to_s.squish.presence }
  normalizes :instructions, with: ->(i) { i.to_s.strip.presence }

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { case_sensitive: false, scope: :owner_user_id }
  validates :muscle_group, inclusion: { in: MUSCLE_GROUPS }
  validates :kind, inclusion: { in: KINDS }
  validates :equipment, length: { maximum: 100 }, allow_nil: true
  validates :instructions, length: { maximum: 2000 }, allow_nil: true

  scope :global, -> { where(owner_user_id: nil) }
  scope :visible_to, ->(user) { where(owner_user_id: [ nil, user.id ]) }

  def global? = owner_user_id.nil?

  # Global exercises are translated by slug (the database keeps English); private ones show what the user typed.
  def display_name
    global? && slug ? I18n.t("exercises.names.#{slug}", default: name) : name
  end
end
