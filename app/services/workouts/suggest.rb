module Workouts
  # Plain progression hint, no AI: when every ticked set of the last finished session reached TOP_REPS repetitions,
  # suggest the heaviest weight + STEP_KG. Otherwise nil (keep the weight and add reps).
  class Suggest
    TOP_REPS = 12
    STEP_KG = 2.5

    def self.call(user:, exercise:)
      return nil unless exercise.kind == "reps"

      last = WorkoutSet.joins(:workout).merge(Workout.finished).where(workouts: { user_id: user.id }, exercise_id: exercise.id, completed: true)
                       .order("workouts.performed_on DESC, workouts.started_at DESC").first
      return nil if last.nil?

      from_sets(WorkoutSet.where(workout_id: last.workout_id, exercise_id: exercise.id, completed: true).to_a)
    end

    # The rule itself, for callers that already hold the last session's completed sets.
    def self.from_sets(sets)
      return nil if sets.empty? || !sets.all? { _1.weight_kg.to_f.positive? && _1.reps.to_i >= TOP_REPS }

      sets.map { _1.weight_kg.to_f }.max + STEP_KG
    end
  end
end
