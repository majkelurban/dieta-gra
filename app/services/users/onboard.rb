module Users
  # Start survey: stores the body profile, the goal and the first weight (required), optional circumferences
  # and training days, computes the daily goals and marks the account as onboarded. All-or-nothing.
  #
  # Calories: Mifflin-St Jeor BMR x 1.4 (light activity, steps are handled separately) plus the pace of the
  # chosen mode (Energy::Target::PACE_KG_WEEK, lose capped at 1% of body weight per week), never below the BMR
  # and never below MIN_KCAL. Protein: 1.8 g/kg. An explicit `calorie_goal` wins over the computed value.
  # Result: user, error (:user_required, :missing, :invalid), fields (names of the offending params), success?.
  class Onboard
    ACTIVITY = 1.4
    MIN_KCAL = 1200
    PROTEIN_PER_KG = 1.8
    REQUIRED = %i[weight_kg height_cm birth_year sex goal_mode].freeze
    NUMBER = /\A\d{1,4}(\.\d{1,2})?\z/

    Result = Data.define(:user, :error, :fields) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, params:)
      @user = user
      @params = params.to_h.symbolize_keys
    end

    def call
      return failure(:user_required) if @user.nil?

      missing = REQUIRED.select { clean(_1).nil? }
      missing << :weight_goal_kg if %w[lose lose_fast gain].include?(clean(:goal_mode)) && clean(:weight_goal_kg).nil?
      return failure(:missing, missing) if missing.any?

      bad = bad_fields
      return failure(:invalid, bad) if bad.any?

      weight = number(:weight_kg)

      goal = @user.user_goal || @user.build_user_goal
      goal.assign_attributes(profile_attributes(goal, weight))
      return failure(:invalid, goal.errors.attribute_names) unless goal.valid?

      measured = BodyMeasurement::CIRCUMFERENCES.to_h { [ _1, @params[_1] ] }.merge(weight_kg: @params[:weight_kg])
      failed = nil
      @user.with_lock do
        next if @user.onboarded?

        ActiveRecord::Base.transaction(requires_new: true) do
          goal.save!
          result = Measurements::Record.call(user: @user, **measured)
          unless result.success?
            failed = result.measurement&.errors&.attribute_names.presence || [ :weight_kg ]
            raise ActiveRecord::Rollback
          end

          @user.update_column(:onboarded_at, Time.current)
        end
      end
      return failure(:invalid, failed) if failed

      Result.new(user: @user, error: nil, fields: [])
    end

    private

    def profile_attributes(goal, weight)
      mode = clean(:goal_mode)
      attrs = { height_cm: int(:height_cm), birth_year: int(:birth_year), sex: clean(:sex), goal_mode: mode,
                weight_goal_kg: number(:weight_goal_kg), training_days: days }
      attrs[:steps_goal] = int(:steps_goal) if clean(:steps_goal)
      kcal = int(:calorie_goal) || computed_kcal(attrs, weight, mode)
      attrs[:calorie_goal] = kcal if kcal
      attrs[:protein_goal_g] = (weight * PROTEIN_PER_KG).round
      attrs
    end

    def computed_kcal(attrs, weight, mode)
      age = Date.current.year - attrs[:birth_year].to_i
      bmr = Energy::Met.bmr(weight_kg: weight, height_cm: attrs[:height_cm], age:, sex: attrs[:sex])
      return nil if bmr.nil? || attrs[:birth_year].nil?

      pace = Energy::Target::PACE_KG_WEEK.fetch(mode, 0.0)
      pace = [ pace, (weight * Energy::Target::MAX_WEEKLY_FRACTION).round(2) ].min if mode.start_with?("lose")
      delta = (mode == "gain" ? 1 : -1) * pace * Energy::Target::KCAL_PER_KG / 7.0
      [ (bmr * ACTIVITY + delta).round(-1), bmr.round, MIN_KCAL ].max.to_i
    end

    # Fields that were given but are not usable (not a number, or outside the allowed range).
    def bad_fields
      bad = %i[weight_kg weight_goal_kg].select { clean(_1) && number(_1).nil? }
      bad += %i[height_cm birth_year steps_goal calorie_goal].select { clean(_1) && int(_1).nil? }
      (BodyMeasurement::CIRCUMFERENCES + [ :weight_kg ]).each do |f|
        value = number(f)
        bad << f if value && !BodyMeasurement::RANGES.fetch(f).cover?(value)
      end
      bad.uniq
    end

    def days
      Array(@params[:training_days]).filter_map { Integer(_1, exception: false) }.select { _1.between?(0, 6) }.uniq.sort
    end

    def clean(key) = @params[key].to_s.strip.tr(",", ".").presence

    def number(key)
      text = clean(key)
      text&.match?(NUMBER) ? BigDecimal(text) : nil
    end

    def int(key)
      text = clean(key)
      text&.match?(/\A\d{1,6}\z/) ? text.to_i : nil
    end

    def failure(error, fields = [])
      Result.new(user: @user, error:, fields:)
    end
  end
end
