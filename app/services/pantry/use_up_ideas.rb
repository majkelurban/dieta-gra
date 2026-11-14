module Pantry
  # For expiring pantry rows: up to LIMIT recipes visible to the user that contain the product,
  # as { product_id => [Recipe, ...] }. One query for all products.
  class UseUpIdeas
    LIMIT = 3

    def self.call(user:, items:)
      ids = items.map(&:product_id)
      return {} if user.nil? || ids.empty?

      rows = RecipeIngredient.where(product_id: ids).joins(:recipe).merge(Recipe.visible_to(user)).includes(:recipe).order("recipes.name")
      rows.group_by(&:product_id).transform_values { |list| list.map(&:recipe).uniq.first(LIMIT) }
    end
  end
end
