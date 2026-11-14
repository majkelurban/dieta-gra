# A gym session. Open until finished_at is set; sets are saved as they are ticked, so nothing is lost if "Finish" is forgotten.
class Workout < ApplicationRecord
  belongs_to :user, inverse_of: :workouts
  belongs_to :activity_log, optional: true
  belongs_to :workout_template, optional: true
  has_many :sets, -> { order(:position, :set_number) }, class_name: "WorkoutSet", dependent: :destroy, inverse_of: :workout

  scope :open, -> { where(finished_at: nil) }
  scope :finished, -> { where.not(finished_at: nil) }

  def open? = finished_at.nil?
  def volume = sets.select(&:completed).sum { _1.weight_kg.to_f * _1.reps.to_i }
  def minutes = open? ? nil : [ ((finished_at - started_at) / 60).round, 1 ].max
end
