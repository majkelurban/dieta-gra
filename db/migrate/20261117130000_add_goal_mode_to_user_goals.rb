class AddGoalModeToUserGoals < ActiveRecord::Migration[8.1]
  def change
    # NULL = no mode chosen: the "Burned" ring keeps the old target (resting + steps goal).
    add_column :user_goals, :goal_mode, :string
    add_check_constraint :user_goals, "goal_mode IS NULL OR goal_mode IN ('lose', 'lose_fast', 'maintain', 'gain')", name: "user_goals_goal_mode_check"
  end
end
