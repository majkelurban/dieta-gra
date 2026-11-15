class CreatorPlanEntry < ApplicationRecord
  belongs_to :creator_plan, inverse_of: :entries
  belongs_to :recipe

  validates :day_index, numericality: { only_integer: true, in: 1..28 }
  validates :meal_type, inclusion: { in: Recipe::MEAL_TYPES }
  validate :day_within_plan

  private

  def day_within_plan
    errors.add(:day_index, :invalid) if creator_plan && day_index && day_index > creator_plan.days_count
  end
end
