module Workouts
  # Saves the exercises of a workout (with the number of sets done) as a new template.
  class TemplateFromWorkout
    def self.call(workout:, name:)
      template = workout.user.workout_templates.new(name: name.to_s.squish.presence || I18n.t("workouts.templates.default_name"))
      groups = workout.sets.group_by(&:exercise_id)
      return template unless template.save

      groups.each_with_index { |(exercise_id, sets), i| template.items.create!(exercise_id:, position: i + 1, target_sets: sets.size.clamp(1, 20)) }
      template
    end
  end
end
