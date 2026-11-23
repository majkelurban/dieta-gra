module Workouts
  # Updates a set of the user's open workout. "82,5" counts as 82.5; blank clears a value. `completed` ticks it.
  class LogSet
    def self.call(...) = new(...).call

    def initialize(user:, set_id:, weight: nil, reps: nil, seconds: nil, distance_m: nil, completed: nil)
      @user = user
      @set_id = set_id.to_s
      @values = { weight_kg: weight, reps:, seconds:, distance_m: }.compact
      @completed = completed
    end

    def call
      set = WorkoutSet.joins(:workout).merge(Workout.open).find_by(id: @set_id, workouts: { user_id: @user.id })
      return nil if set.nil?

      set.assign_attributes(@values.transform_values { _1.to_s.strip.tr(",", ".").presence })
      unless @completed.nil?
        set.completed = ActiveModel::Type::Boolean.new.cast(@completed)
        set.completed_at = set.completed ? Time.current : nil
      end
      saved = set.save
      Game::Hooks.set_logged(@user, set) if saved && !@completed.nil?
      set
    end
  end
end
