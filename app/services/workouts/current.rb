module Workouts
  # The user's open workout. One that has been untouched for STALE_AFTER is closed automatically at its last ticked set
  # (or discarded when empty), so a forgotten "Finish" does not stretch the duration; then nil is returned.
  class Current
    STALE_AFTER = 6.hours

    def self.call(user:)
      workout = user.workouts.open.first
      return nil if workout.nil?

      touched = [ workout.updated_at, workout.sets.maximum(:updated_at) ].compact.max
      if touched < STALE_AFTER.ago
        Finish.call(workout:, at: workout.sets.maximum(:completed_at) || touched)
        return nil
      end
      workout
    end
  end
end
