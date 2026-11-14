module Workouts
  # The user's open workout. One that has been idle for STALE_AFTER is closed automatically at its last ticked set
  # (or discarded when empty), so a forgotten "Finish" does not stretch the duration; then nil is returned.
  class Current
    STALE_AFTER = 6.hours

    def self.call(user:)
      workout = user.workouts.open.first
      return nil if workout.nil?

      last = workout.sets.maximum(:completed_at) || workout.started_at
      if last < STALE_AFTER.ago
        Finish.call(workout:, at: last)
        return nil
      end
      workout
    end
  end
end
