module Recipes
  # Computes a recipe for another calorie level. Pure calculation: reads, never writes.
  #
  # `target_kcal` is the energy of the whole recipe (all servings). `fixed` ingredients keep
  # their grams (salt, spices); `linear` ones are multiplied by one common factor so that the
  # total hits the target. Then every line is rounded by its `rounding` rule and the macros
  # are computed from the ROUNDED grams, so the result shows the real energy, and
  # `deviation_kcal` (actual - target) tells how far rounding pushed it.
  #
  # Fails when the recipe has no ingredients, the target is not positive, there is no linear
  # ingredient to scale, or the fixed part alone already reaches the target (factor <= 0).
  #
  # Result: `lines` (ingredient, grams, pieces, kcal, protein, fat, carbs, fiber), `totals`,
  # `factor`, `deviation_kcal`, `error` (symbol) and `success?`.
  class Scale
    Line = Data.define(:ingredient, :grams, :pieces, :kcal, :protein, :fat, :carbs, :fiber)
    Totals = Data.define(:kcal, :protein, :fat, :carbs, :fiber)

    Result = Data.define(:lines, :totals, :factor, :deviation_kcal, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(recipe:, target_kcal:)
      @recipe = recipe
      @target = target_kcal
    end

    def call
      return failure(:invalid_target) unless @target.is_a?(Numeric) && @target.to_d.positive?

      ingredients = @recipe.ingredients.includes(:product).to_a
      return failure(:no_ingredients) if ingredients.empty?

      target = @target.to_d
      fixed_kcal = kcal_of(ingredients.select { _1.scale_mode == "fixed" }, &:grams)
      linear = ingredients.select { _1.scale_mode == "linear" }
      linear_kcal = kcal_of(linear, &:grams)
      return failure(:nothing_to_scale) if linear_kcal.zero?

      factor = (target - fixed_kcal) / linear_kcal
      return failure(:target_too_low) unless factor.positive?

      lines = ingredients.map { |ing| build_line(ing, ing.scale_mode == "linear" ? factor : 1) }
      totals = Totals.new(**%i[kcal protein fat carbs fiber].index_with { |k| lines.sum(&k).round(1) })
      Result.new(lines:, totals:, factor: factor.round(4), deviation_kcal: (totals.kcal - target).round(1), error: nil)
    end

    private

    def kcal_of(list)
      list.sum { |ing| ing.product.kcal_100g * yield(ing) / 100 }
    end

    def build_line(ing, factor)
      grams, pieces = round(ing, ing.grams * factor)
      p = ing.product
      per = ->(value) { ((value || 0) * grams / 100).round(1) }
      Line.new(ingredient: ing, grams:, pieces:, kcal: per.(p.kcal_100g), protein: per.(p.protein_100g),
               fat: per.(p.fat_100g), carbs: per.(p.carbs_100g), fiber: per.(p.fiber_100g))
    end

    # Returns [grams, pieces]; pieces only for piece-based rounding.
    def round(ing, grams)
      piece = ing.product.grams_per_piece
      case ing.rounding
      when "whole"
        pieces = [ (grams / piece).round, 1 ].max
        [ pieces * piece, pieces.to_d ]
      when "half"
        pieces = [ (grams / piece * 2).round / 2.to_d, 0.5.to_d ].max
        [ pieces * piece, pieces ]
      when "step_5g" then [ [ (grams / 5).round * 5, 5 ].max.to_d, nil ]
      else [ grams.round(1), nil ]
      end
    end

    def failure(error)
      Result.new(lines: [], totals: nil, factor: nil, deviation_kcal: nil, error:)
    end
  end
end
