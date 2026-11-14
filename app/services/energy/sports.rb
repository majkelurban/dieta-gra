module Energy
  # Gross MET per sport, 2024 Adult Compendium of Physical Activities (pacompendium.com). The resting MET 1 is
  # subtracted when counting, because the BMR already holds it. Walking is not here: it is counted from steps.
  # running 9.8 (about 6 mph) and strength 6.0 (vigorous) are the least certain picks.
  module Sports
    MET = {
      "running" => 9.8,    # ~6 mph; not re-checked in the 2024 table
      "cycling" => 7.0,    # 01016 moderate pace
      "swimming" => 5.8,   # 18240 freestyle, slow, recreational
      "strength" => 6.0,   # 02050 vigorous effort
      "football" => 7.0,   # 15610 casual
      "climbing" => 8.0,   # 15533 general
      "yoga" => 2.3,       # 02150 Hatha
      "tennis" => 6.8,     # 15675 moderate
      "jump_rope" => 8.3,  # 15552 slow pace
      "other" => 5.0
    }.freeze

    module_function

    def kcal(sport:, minutes:, weight_kg:)
      met = MET[sport.to_s]
      return 0.0 if met.nil? || weight_kg.nil? || minutes.to_i <= 0

      Met.kcal(met: met - Met::REST_MET, weight_kg:, hours: minutes.to_f / 60)
    end
  end
end
