class AllowMaintainGameBosses < ActiveRecord::Migration[8.1]
  # Seasons (a monthly boss for the maintain goal) are bosses with mode "maintain".
  def change
    remove_check_constraint :game_bosses, name: "game_bosses_mode_check", if_exists: true
    add_check_constraint :game_bosses, "mode IN ('lose', 'gain', 'maintain')", name: "game_bosses_mode_check"
  end
end
