module Workouts
  # Everything the workout screen shows per exercise, in a fixed number of queries whatever the number of
  # exercises: records broken in this workout, the last completed set of a finished session, and the
  # progression hint (same rule as Suggest). Keeps queries out of the view.
  class ScreenData
    Exercise = Data.define(:last, :hint)
    Result = Data.define(:records, :per_exercise) do
      def for(exercise) = per_exercise[exercise.id] || Exercise.new(nil, nil)
    end

    def self.call(user:, workout:, exercises:)
      records = workout.open? ? [] : ExerciseRecord.where(user:, workout_set_id: workout.sets.map(&:id)).where.not(previous_value: nil).includes(:exercise).to_a
      Result.new(records, per_exercise(user, workout, exercises))
    end

    def self.per_exercise(user, workout, exercises)
      ids = exercises.map(&:id)
      return {} if ids.empty?

      # Latest finished session per exercise, then that session's completed sets.
      sets = WorkoutSet.joins(:workout).merge(Workout.finished).where(workouts: { user_id: user.id }, exercise_id: ids, completed: true)
                       .order("workouts.performed_on DESC, workouts.started_at DESC, workout_sets.set_number DESC").select("workout_sets.*").to_a
      by_exercise = sets.group_by(&:exercise_id)
      exercises.to_h do |ex|
        list = by_exercise[ex.id] || []
        last = list.first
        hint = workout.open? && ex.kind == "reps" && last ? Suggest.from_sets(list.select { _1.workout_id == last.workout_id }) : nil
        [ ex.id, Exercise.new(last, hint) ]
      end
    end
    private_class_method :per_exercise
  end
end
