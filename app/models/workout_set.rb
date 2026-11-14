class WorkoutSet < ApplicationRecord
  belongs_to :workout, inverse_of: :sets
  belongs_to :exercise

  validates :weight_kg, numericality: { in: 0..1000 }, allow_nil: true
  validates :reps, numericality: { only_integer: true, in: 0..1000 }, allow_nil: true
  validates :seconds, numericality: { only_integer: true, in: 0..86_400 }, allow_nil: true
  validates :distance_m, numericality: { only_integer: true, in: 0..1_000_000 }, allow_nil: true

  # Epley estimate of the one-rep max; nil when it makes no sense.
  def estimated_1rm = weight_kg.to_f.positive? && reps.to_i.positive? ? (weight_kg * (1 + reps / 30.0)).round(1) : nil
end
