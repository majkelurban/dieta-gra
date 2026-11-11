# One planned meal: a recipe on a day in a slot (meal type). Many entries per slot are allowed.
# `food_log_entry` is set once the meal was eaten; eaten entries are not changed any more.
class MealPlanEntry < ApplicationRecord
  SOURCES = %w[manual creator_plan auto].freeze

  belongs_to :user, inverse_of: :meal_plan_entries
  belongs_to :recipe
  belongs_to :food_log_entry, optional: true

  validates :planned_on, presence: true
  validates :meal_type, inclusion: { in: Recipe::MEAL_TYPES }
  validates :source, inclusion: { in: SOURCES }
  validates :position, numericality: { only_integer: true, in: 0..32_767 }
  validates :target_kcal, numericality: { greater_than: 0, less_than_or_equal_to: 100_000 }, allow_nil: true
  validate :food_log_entry_of_same_user

  scope :for_day, ->(date) { where(planned_on: date) }
  scope :ordered, -> { order(:planned_on, :meal_type, :position, :id) }
  scope :uneaten, -> { where(food_log_entry_id: nil) }

  def eaten? = food_log_entry_id.present?

  private

  def food_log_entry_of_same_user
    errors.add(:food_log_entry, :invalid) if food_log_entry && food_log_entry.user_id != user_id
  end
end
