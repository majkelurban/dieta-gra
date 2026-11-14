module Recipes
  # The user's liked recipes (score 1) that are still visible to them (public or own), most recently
  # rated first. Read-only; an array of Recipe records.
  class Favourites
    def self.call(user:)
      return [] if user.nil?

      Recipe.visible_to(user).joins(:ratings).where(recipe_ratings: { user_id: user.id, score: 1 })
            .order("recipe_ratings.updated_at DESC, recipes.id").to_a
    end
  end
end
