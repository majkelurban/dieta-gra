class RecipeStep < ApplicationRecord
  belongs_to :recipe, inverse_of: :steps

  normalizes :body, with: ->(b) { b.strip }

  validates :position, numericality: { only_integer: true, in: 0..999 }
  validates :body, presence: true, length: { maximum: 5000 }
  validates :minutes, numericality: { only_integer: true, in: 0..10_000 }, allow_nil: true
  validates :hands_on, inclusion: { in: [ true, false ] }
  validates :position, uniqueness: { scope: :recipe_id }
end
