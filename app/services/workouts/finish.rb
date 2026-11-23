module Workouts
  # Closes a workout at `at`. Unticked sets are dropped. With no ticked set the workout is deleted. Otherwise an
  # ActivityLog "strength" is created for the duration, so the burn (Energy::DailyBurn) picks it up.
  class Finish
    def self.call(...) = new(...).call

    def initialize(workout:, at: Time.current)
      @workout = workout
      @at = at
    end

    def call
      return :already_finished unless @workout.open?

      Workout.transaction do
        @workout.sets.where(completed: false).delete_all
        if @workout.sets.reload.none?
          @workout.destroy
          next :discarded
        end
        finished = [ @at, @workout.started_at + 1.minute ].max
        @workout.update!(finished_at: finished)
        log = @workout.user.activity_logs.create!(performed_on: @workout.performed_on, sport: "strength", minutes: @workout.minutes.clamp(1, 1440))
        @workout.update!(activity_log: log)
        UpdateRecords.call(workout: @workout.reload)
        Game::Hooks.workout_finished(@workout)
        :finished
      end
    end
  end
end
