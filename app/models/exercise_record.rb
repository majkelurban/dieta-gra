class ExerciseRecord < ApplicationRecord
  KINDS = %w[max_weight max_reps max_volume best_time best_distance].freeze

  belongs_to :user
  belongs_to :exercise
  belongs_to :workout_set, optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :value, numericality: { greater_than: 0 }

  # A record that beat an earlier one (the first value of an exercise is only a baseline).
  def broken? = previous_value.present?
end
