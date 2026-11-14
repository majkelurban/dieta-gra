module Energy
  # The one place with the burn formulas and constants. All values are estimates (shown with ~).
  module Met
    DEFAULT_WEIGHT_KG = 80.0  # assumed until the user records a weight
    WALK_MET = 3.5            # walking at an easy pace (gross MET)
    REST_MET = 1.0            # already counted in the BMR, so subtracted from walking
    STEPS_PER_MINUTE = 100.0  # assumed cadence
    SEX_OFFSET = { "male" => 5, "female" => -161, "unspecified" => -78 }.freeze # unspecified = the average of the two

    module_function

    # Mifflin-St Jeor, kcal per day. Nil when any input is missing.
    def bmr(weight_kg:, height_cm:, age:, sex: "unspecified")
      return nil if [ weight_kg, height_cm, age ].any?(&:nil?)

      (10 * weight_kg.to_f + 6.25 * height_cm.to_f - 5 * age.to_f + SEX_OFFSET.fetch(sex.to_s, SEX_OFFSET["unspecified"])).clamp(0, Float::INFINITY)
    end

    # kcal = MET x kg x hours.
    def kcal(met:, weight_kg:, hours:)
      met.to_f * weight_kg.to_f * hours.to_f
    end

    def walking_kcal(steps:, weight_kg:)
      return 0.0 if weight_kg.nil? || steps.to_i <= 0

      kcal(met: WALK_MET - REST_MET, weight_kg:, hours: steps.to_f / STEPS_PER_MINUTE / 60)
    end
  end
end
