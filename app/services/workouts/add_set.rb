module Workouts
  # Adds a set of `exercise` to the user's open workout (starting one when needed). The values are prefilled from the
  # same set number of the last time, else from the previous set in this workout. Returns the WorkoutSet or nil.
  class AddSet
    def self.call(...) = new(...).call

    def initialize(user:, exercise_id:)
      @user = user
      @exercise_id = exercise_id.to_s
    end

    def call
      exercise = Exercise.visible_to(@user).find_by(id: @exercise_id)
      return nil if exercise.nil?

      workout = Current.call(user: @user) || start
      mine = workout.sets.select { _1.exercise_id == exercise.id }
      number = (mine.map(&:set_number).max || 0) + 1
      position = mine.first&.position || ((workout.sets.map(&:position).max || 0) + 1)
      seed = previous(exercise, number, workout) || mine.last
      workout.sets.create!(exercise:, position:, set_number: number,
                           weight_kg: seed&.weight_kg, reps: seed&.reps, seconds: seed&.seconds, distance_m: seed&.distance_m)
    rescue ActiveRecord::RecordNotUnique
      retry
    end

    private

    def start
      @user.workouts.create!(performed_on: FoodLog::Entries.today_for(@user), started_at: Time.current)
    end

    def previous(exercise, number, workout)
      WorkoutSet.joins(:workout).where(workouts: { user_id: @user.id }, exercise_id: exercise.id, completed: true)
                .where.not(workout_id: workout.id).where(set_number: number).order("workouts.performed_on DESC, workout_sets.created_at DESC").first
    end
  end
end
