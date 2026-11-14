module Pantry
  # What a planned meal needs from the pantry. Shared by Allocate (reserving) and Consume (eating).
  module Needs
    module_function

    # [[product, grams], ...] for ONE portion (grams summed per product, so rounding to pieces
    # happens once per product), or [nil, reason]. Uses Recipes::Scale when the entry has a target
    # kcal, otherwise the recipe's stored grams.
    def for_entry(entry)
      return [ [], nil ] if entry.product? # a product entry reserves and takes nothing

      recipe = entry.recipe
      if entry.target_kcal
        scaled = Recipes::Scale.call(recipe:, target_kcal: entry.target_kcal, exclude: entry.excluded_ingredient_ids)
        return [ nil, scaled.error ] unless scaled.success?

        [ merge(scaled.lines.map { |line| [ line.ingredient.product, line.grams ] }), nil ]
      else
        ingredients = recipe.ingredients.to_a.reject { entry.excluded_ingredient_ids.include?(_1.id) }
        return [ nil, :no_ingredients ] if ingredients.empty?

        [ merge(ingredients.map { |ing| [ ing.product, ing.grams ] }), nil ]
      end
    end

    def merge(pairs)
      pairs.group_by { |product, _| product.id }.values.map { |group| [ group.first[0], group.sum { |_, grams| grams } ] }
    end

    # The need in the unit of the pantry row; pieces are rounded UP to whole pieces. nil when a
    # pieces row has no piece weight to convert with.
    def in_unit(item, grams)
      return grams.ceil(2) unless item.pieces?

      weight = item.product.grams_per_piece
      weight && (grams / weight).ceil.to_d
    end
  end
end
