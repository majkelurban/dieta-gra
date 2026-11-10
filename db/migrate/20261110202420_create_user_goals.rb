class CreateUserGoals < ActiveRecord::Migration[8.1]
  def change
    create_table :user_goals, id: false do |t|
      t.uuid :user_id, null: false, primary_key: true
      t.integer :calorie_goal, null: false, default: 2000
      t.integer :protein_goal_g, null: false, default: 130
      t.integer :fat_goal_g
      t.integer :carbs_goal_g
      t.integer :steps_goal, null: false, default: 7000
      t.decimal :weight_goal_kg, precision: 5, scale: 1

      t.timestamps
    end
    add_foreign_key :user_goals, :users, on_delete: :cascade

    add_check_constraint :user_goals, "calorie_goal BETWEEN 1 AND 20000", name: "user_goals_calorie_goal_check"
    add_check_constraint :user_goals, "protein_goal_g BETWEEN 0 AND 1000", name: "user_goals_protein_goal_g_check"
    add_check_constraint :user_goals, "fat_goal_g IS NULL OR fat_goal_g BETWEEN 0 AND 1000",
                         name: "user_goals_fat_goal_g_check"
    add_check_constraint :user_goals, "carbs_goal_g IS NULL OR carbs_goal_g BETWEEN 0 AND 2000",
                         name: "user_goals_carbs_goal_g_check"
    add_check_constraint :user_goals, "steps_goal BETWEEN 0 AND 200000", name: "user_goals_steps_goal_check"
    add_check_constraint :user_goals, "weight_goal_kg IS NULL OR (weight_goal_kg > 0 AND weight_goal_kg < 1000)",
                         name: "user_goals_weight_goal_kg_check"
  end
end
