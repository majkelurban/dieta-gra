class UserGoal < ApplicationRecord
  self.primary_key = :user_id

  belongs_to :user, inverse_of: :user_goal

  validates :calorie_goal, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 20_000 }
  validates :protein_goal_g, numericality: { only_integer: true, in: 0..1000 }
  validates :fat_goal_g, numericality: { only_integer: true, in: 0..1000 }, allow_nil: true
  validates :carbs_goal_g, numericality: { only_integer: true, in: 0..2000 }, allow_nil: true
  validates :steps_goal, numericality: { only_integer: true, in: 0..200_000 }
  validates :weight_goal_kg, numericality: { greater_than: 0, less_than: 1000 }, allow_nil: true
  validates :height_cm, numericality: { only_integer: true, in: 80..250 }, allow_nil: true
  validates :birth_year, numericality: { only_integer: true, in: 1900..2100 }, allow_nil: true
  validate :birth_year_not_in_future
  MODES = %w[lose lose_fast maintain gain].freeze

  validates :goal_mode, inclusion: { in: MODES }, allow_nil: true
  validates :sex, inclusion: { in: %w[male female unspecified] }
  validates :waist_goal_cm, :belly_goal_cm, numericality: { greater_than_or_equal_to: 10, less_than_or_equal_to: 300 }, allow_nil: true

  private

  def birth_year_not_in_future
    errors.add(:birth_year, :less_than_or_equal_to, count: Date.current.year) if birth_year && birth_year > Date.current.year
  end
end
