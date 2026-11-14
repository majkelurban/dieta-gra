module Workouts
  # The user's open workout, or a new one for today. With a template the sets are created at once (values prefilled
  # from the last time); an already open workout is never merged with a template.
  class Start
    def self.call(user:, template: nil)
      open = Current.call(user:)
      return open if open

      workout = user.workouts.create!(performed_on: FoodLog::Entries.today_for(user), started_at: Time.current, workout_template: (template if template&.user_id == user.id))
      workout.workout_template&.items&.each { |item| item.target_sets.times { AddSet.call(user:, exercise_id: item.exercise_id) } }
      workout
    rescue ActiveRecord::RecordNotUnique
      retry
    end
  end
end
