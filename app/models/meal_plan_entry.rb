# One planned item: EITHER a recipe (a meal) OR a product amount (`grams`) on a day in a slot
# (meal type). Many entries per slot are allowed. A product entry has no `target_kcal` (it is fixed).
# `food_log_entry` is set once the meal was eaten; eaten entries are not changed any more.
class MealPlanEntry < ApplicationRecord
  SOURCES = %w[manual creator_plan auto].freeze

  belongs_to :user, inverse_of: :meal_plan_entries
  belongs_to :recipe, optional: true
  belongs_to :product, optional: true
  belongs_to :food_log_entry, optional: true
  has_many :pantry_allocations, inverse_of: :meal_plan_entry
  has_many :exclusions, class_name: "MealPlanEntryExclusion", dependent: :destroy, inverse_of: :meal_plan_entry

  validates :planned_on, presence: true
  validates :meal_type, inclusion: { in: Recipe::MEAL_TYPES }
  validates :source, inclusion: { in: SOURCES }
  validates :position, numericality: { only_integer: true, in: 0..32_767 }
  validates :target_kcal, numericality: { greater_than: 0, less_than_or_equal_to: 100_000 }, allow_nil: true
  validate :recipe_xor_product
  validate :product_amount
  validate :food_log_entry_of_same_user

  scope :for_day, ->(date) { where(planned_on: date) }
  # Chronological: day, then slot in the order of the day (not alphabetical), then position.
  # A static literal on purpose (keeps the SQL checker quiet); a spec keeps it in line with Recipe::MEAL_TYPES.
  SLOT_ORDER_SQL = Arel.sql("CASE meal_type WHEN 'breakfast' THEN 0 WHEN 'lunch' THEN 1 WHEN 'dinner' THEN 2 WHEN 'snack' THEN 3 END").freeze
  scope :ordered, -> { order(:planned_on, SLOT_ORDER_SQL, :position, :id) }
  scope :uneaten, -> { where(food_log_entry_id: nil) }

  def eaten? = food_log_entry_id.present?
  def product? = product_id.present?

  # Ids of the recipe ingredients this entry leaves out (empty for a product entry).
  def excluded_ingredient_ids = exclusions.map(&:recipe_ingredient_id)

  # Recipe or product name, for labels.
  def display_name = product? ? product.name : recipe.name

  private

  def recipe_xor_product
    errors.add(:base, :recipe_or_product) if recipe_id.nil? == product_id.nil?
  end

  # A product entry needs an amount and has no calorie target; a recipe entry has no grams.
  def product_amount
    if product_id.present?
      errors.add(:grams, :not_a_number) if grams.nil?
      errors.add(:grams, :greater_than, count: 0) if grams && grams <= 0
      errors.add(:grams, :less_than_or_equal_to, count: 100_000) if grams && grams > 100_000
      errors.add(:target_kcal, :present) if target_kcal.present?
    elsif grams.present?
      errors.add(:grams, :present)
    end
  end

  def food_log_entry_of_same_user
    errors.add(:food_log_entry, :invalid) if food_log_entry && food_log_entry.user_id != user_id
  end
end
