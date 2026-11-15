class AddKCheckToCreatorPlanStats < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :creator_plan_stats,
      "(enough_data AND active_users >= 5) OR (NOT enough_data AND active_users IS NULL AND new_users IS NULL AND dropped_users IS NULL AND meals_eaten_pct IS NULL AND streak_buckets IS NULL AND weight_change_buckets IS NULL AND top_swapped_recipes IS NULL AND worst_rated_recipes IS NULL)",
      name: "creator_plan_stats_k_check"
  end
end
