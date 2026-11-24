class AddTrainingDaysToUserGoals < ActiveRecord::Migration[8.1]
  def change
    # Weekdays (0 = Sunday .. 6 = Saturday) the user plans to train. Drives the weekly workout quest only.
    add_column :user_goals, :training_days, :integer, array: true, default: [], null: false
  end
end
