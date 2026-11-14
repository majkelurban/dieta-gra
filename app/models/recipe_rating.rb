# One user's rating of one recipe: -1 (dislike), 0 (ok), 1 (like), with an optional short note.
# One row per user and recipe (the latest rating wins); it feeds favourites and, later, the autoplanner.
class RecipeRating < ApplicationRecord
  SCORES = [ -1, 0, 1 ].freeze

  belongs_to :user, inverse_of: :recipe_ratings
  belongs_to :recipe, inverse_of: :ratings

  validates :score, inclusion: { in: SCORES }
  validates :note, length: { maximum: 200 }
  validates :recipe_id, uniqueness: { scope: :user_id }
end
