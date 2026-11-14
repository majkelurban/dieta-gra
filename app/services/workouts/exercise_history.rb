module Workouts
  # Finished sessions of one exercise for a user, newest first, with records. Sessions: date, ticked sets.
  class ExerciseHistory
    Session = Data.define(:date, :sets, :volume)
    Result = Data.define(:sessions, :max_weight, :best_1rm, :best_volume)

    def self.call(...) = new(...).call

    def initialize(user:, exercise:)
      @user = user
      @exercise = exercise
    end

    def call
      sets = WorkoutSet.joins(:workout).merge(Workout.finished).where(workouts: { user_id: @user.id }, exercise_id: @exercise.id, completed: true)
                       .includes(:workout).order("workouts.performed_on DESC, workout_sets.set_number").to_a
      sessions = sets.group_by { _1.workout.performed_on }.map do |date, list|
        Session.new(date:, sets: list, volume: list.sum { _1.weight_kg.to_f * _1.reps.to_i })
      end
      Result.new(sessions:, max_weight: sets.filter_map(&:weight_kg).max, best_1rm: sets.filter_map(&:estimated_1rm).max, best_volume: sessions.map(&:volume).max)
    end
  end
end
