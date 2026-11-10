class UserGoal < ApplicationRecord
  self.primary_key = :user_id

  belongs_to :user

  validates :calorie_goal, numericality: { only_integer: true, greater_than: 0 }
  validates :protein_goal_g, :steps_goal, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :fat_goal_g, :carbs_goal_g,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validates :weight_goal_kg, numericality: { greater_than: 0 }, allow_nil: true
end
