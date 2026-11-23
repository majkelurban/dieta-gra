module Workouts
  # One submit of the workout screen. First every value in the form is saved (so nothing typed is lost), then at most
  # one action: toggle a set, add a set / exercise, remove the last set of an exercise, or finish.
  class Save
    VALUE_KEYS = %w[weight reps seconds distance_m].freeze
    Result = Data.define(:outcome, :exercise_id, :invalid)

    def self.call(...) = new(...).call

    def initialize(user:, workout:, sets: {}, toggle: nil, add: nil, remove_last: nil, finish: false)
      @user = user
      @workout = workout
      @sets = sets.is_a?(Hash) ? sets : {}
      @toggle = toggle.to_s
      @add = add.to_s
      @remove_last = remove_last.to_s
      @finish = finish
    end

    def call
      return Result.new(:closed, nil, false) unless @workout.open?

      @workout.touch
      invalid = save_values
      exercise_id = act
      return Result.new(Finish.call(workout: @workout.reload), nil, invalid) if @finish

      Result.new(:ok, exercise_id, invalid)
    end

    private

    def save_values
      @sets.map do |id, vals|
        next false unless vals.is_a?(Hash)

        set = LogSet.call(user: @user, set_id: id, **vals.slice(*VALUE_KEYS).symbolize_keys)
        set&.errors&.any?
      end.any?
    end

    def act
      if @toggle.present?
        set = @workout.sets.find_by(id: @toggle)
        LogSet.call(user: @user, set_id: set.id, completed: !set.completed) if set
        set&.exercise_id
      elsif @add.present?
        AddSet.call(user: @user, exercise_id: @add)&.exercise_id
      elsif @remove_last.present?
        last = @workout.sets.where(exercise_id: @remove_last).order(:set_number).last
        if last&.destroy
          Game::Hooks.set_removed(@user, last)
        end
        nil
      end
    end
  end
end
