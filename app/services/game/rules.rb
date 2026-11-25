module Game
  # XP per kind (starting values, tuned later) and the daily caps that stop farming by mass clicking.
  # steps_goal is variable: Game::Hooks gives 10 XP for half of the steps goal and 20 for all of it.
  module Rules
    XP = {
      meal_eaten: 10, product_logged: 5, meal_rated: 5, supplement_taken: 3, set_logged: 2, workout_finished: 40,
      measurement: 10, steps_goal: 20, list_finished: 20, personal_record: 25, quest_daily: 15, quest_weekly: 50, boss: 100, boss_final: 300
    }.freeze

    # Events of this kind per day that still pay. A later one is simply not rewarded.
    DAILY_CAP = {
      meal_eaten: 8, product_logged: 8, meal_rated: 10, supplement_taken: 10, set_logged: 20, workout_finished: 2,
      personal_record: 5
    }.freeze
  end
end
