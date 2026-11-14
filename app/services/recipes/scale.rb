module Recipes
  # Computes a recipe for another calorie level. Pure calculation: reads, never writes.
  #
  # `target_kcal` is the energy of ONE portion (a recipe's grams are per portion; `batch_servings` is only a cooking hint). `fixed` ingredients keep
  # their grams (salt, spices); `linear` ones are multiplied by one common factor so that the
  # total hits the target. Then every line is rounded by its `rounding` rule and the macros
  # are computed from the ROUNDED grams, so the result shows the real energy, and
  # `deviation_kcal` (actual - target) tells how far rounding pushed it.
  #
  # `fixed` lines are never rounded: they keep their exact grams, whatever `rounding` says.
  # Rounding minimums (1 piece, 0.5 piece, 5 g) are applied after the factor, so at low targets
  # the total can land far from the target: ALWAYS check `deviation_kcal`. Lines and totals are
  # for ONE portion. `factor` is
  # rounded to 4 places for display only, do not recompute grams from it. Per-line macros are
  # rounded to 1 decimal before summing, so totals can differ by ~0.1 per line from exact values.
  #
  # `exclude` is a list of ingredient ids that are left out BEFORE anything is computed: the rest is
  # not rescaled to make up for them (the target is the target of what remains). Leaving out every
  # ingredient is :no_ingredients.
  #
  # Fails (`error` symbol) when: the target is not a finite number in 1..100_000
  # (:invalid_target), the recipe has no saved ingredients (:no_ingredients), there is no linear
  # energy to scale (:nothing_to_scale), the fixed part alone reaches the target (:target_too_low)
  # or a piece-rounded product lost its piece weight (:piece_weight_missing).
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

    MAX_TARGET_KCAL = 100_000

    def initialize(recipe:, target_kcal:, exclude: [])
      @recipe = recipe
      @target = target_kcal
      @exclude = Array(exclude)
    end

    def call
      return failure(:invalid_target) unless valid_target?

      # Uses ingredients (and products) the caller already preloaded, to avoid N+1 on lists.
      ingredients = @recipe.ingredients.loaded? ? @recipe.ingredients.to_a : @recipe.ingredients.includes(:product).to_a
      ingredients = ingredients.reject { @exclude.include?(_1.id) }
      return failure(:no_ingredients) if ingredients.empty?

      return failure(:piece_weight_missing) if ingredients.any? { piece_rounded_without_weight?(_1) }

      target = @target.to_d
      fixed_kcal = kcal_of(ingredients.select { _1.scale_mode == "fixed" }, &:grams)
      linear = ingredients.select { _1.scale_mode == "linear" }
      linear_kcal = kcal_of(linear, &:grams)
      return failure(:nothing_to_scale) if linear_kcal.zero?

      factor = (target - fixed_kcal) / linear_kcal
      return failure(:target_too_low) unless factor.positive?

      lines = ingredients.map { |ing| build_line(ing, factor) }
      totals = Totals.new(**%i[kcal protein fat carbs fiber].index_with { |k| lines.sum(&k).round(1) })
      Result.new(lines:, totals:, factor: factor.round(4), deviation_kcal: (totals.kcal - target).round(1), error: nil)
    end

    private

    def valid_target?
      @target.is_a?(Numeric) && (!@target.respond_to?(:finite?) || @target.finite?) &&
        @target.to_d.between?(1, MAX_TARGET_KCAL)
    end

    def piece_rounded_without_weight?(ing)
      RecipeIngredient::PIECE_ROUNDINGS.include?(ing.rounding) && ing.scale_mode == "linear" && ing.product.grams_per_piece.nil?
    end

    def kcal_of(list)
      list.sum { |ing| ing.product.kcal_100g * yield(ing) / 100 }
    end

    def build_line(ing, factor)
      grams, pieces = ing.scale_mode == "fixed" ? [ ing.grams, nil ] : round_line(ing, ing.grams * factor)
      p = ing.product
      per = ->(value) { ((value || 0) * grams / 100).round(1) }
      Line.new(ingredient: ing, grams:, pieces:, kcal: per.(p.kcal_100g), protein: per.(p.protein_100g),
               fat: per.(p.fat_100g), carbs: per.(p.carbs_100g), fiber: per.(p.fiber_100g))
    end

    # Returns [grams, pieces]; pieces only for piece-based rounding.
    def round_line(ing, grams)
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
