module Workouts
  # Run from Finish: for each exercise of the workout, compares the best ticked set per kind with the stored record.
  # Strictly better replaces it (previous_value kept); the first value is stored as a baseline without previous_value.
  class UpdateRecords
    def self.call(...) = new(...).call

    def initialize(workout:)
      @workout = workout
      @user = workout.user
    end

    def call
      @workout.sets.select(&:completed).group_by(&:exercise).each do |exercise, sets|
        candidates(exercise, sets).each { |kind, (value, set)| apply(exercise, kind, value, set) }
      end
    end

    private

    def candidates(exercise, sets)
      case exercise.kind
      when "time" then { "best_time" => best(sets) { _1.seconds } }
      when "distance" then { "best_distance" => best(sets) { _1.distance_m } }
      else
        { "max_weight" => best(sets) { _1.weight_kg }, "max_reps" => best(sets) { _1.reps },
          "max_volume" => best(sets) { _1.weight_kg.to_f * _1.reps.to_i } }
      end.select { |_, (v, _)| v.to_f.positive? }
    end

    def best(sets)
      set = sets.max_by { yield(_1).to_f }
      [ yield(set), set ]
    end

    def apply(exercise, kind, value, set)
      record = ExerciseRecord.find_or_initialize_by(user: @user, exercise:, kind:)
      return if record.persisted? && record.value >= value

      record.previous_value = record.value if record.persisted?
      record.update!(value:, workout_set: set, achieved_on: @workout.performed_on)
      Game::Hooks.personal_record(@user, record, @workout) if record.previous_value
    end
  end
end
