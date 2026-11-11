class RecipeTag < ApplicationRecord
  belongs_to :recipe, inverse_of: :tags

  normalizes :tag, with: ->(t) { t.squish.downcase }

  validates :tag, presence: true, length: { maximum: 50 }, uniqueness: { case_sensitive: false, scope: :recipe_id }
end
