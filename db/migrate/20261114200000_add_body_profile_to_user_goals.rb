class AddBodyProfileToUserGoals < ActiveRecord::Migration[8.1]
  def change
    add_column :user_goals, :height_cm, :integer
    add_column :user_goals, :birth_year, :integer
    add_column :user_goals, :sex, :string, null: false, default: "unspecified"
    add_check_constraint :user_goals, "height_cm IS NULL OR height_cm BETWEEN 80 AND 250", name: "user_goals_height_cm_check"
    add_check_constraint :user_goals, "birth_year IS NULL OR birth_year BETWEEN 1900 AND 2100", name: "user_goals_birth_year_check"
    add_check_constraint :user_goals, "sex IN ('male','female','unspecified')", name: "user_goals_sex_check"
  end
end
