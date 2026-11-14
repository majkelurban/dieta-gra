class WorkoutTemplateExercise < ApplicationRecord
  belongs_to :workout_template, inverse_of: :items
  belongs_to :exercise

  validates :target_sets, numericality: { only_integer: true, in: 1..20 }
end
