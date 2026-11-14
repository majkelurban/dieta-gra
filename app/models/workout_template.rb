class WorkoutTemplate < ApplicationRecord
  belongs_to :user, inverse_of: :workout_templates
  has_many :items, -> { order(:position) }, class_name: "WorkoutTemplateExercise", dependent: :destroy, inverse_of: :workout_template

  validates :name, length: { in: 1..60 }
end
