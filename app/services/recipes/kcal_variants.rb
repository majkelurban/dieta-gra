module Recipes
  # Ready-made calorie options for adding a recipe to the plan, so nobody types numbers: the
  # recipe as stored (`target_kcal` nil, "as in the recipe") and scaled versions at 75%, 125%
  # and 150% of its energy, the target rounded to 10 kcal. Scaling is done by Recipes::Scale; a
  # variant it cannot calculate, or that lands more than 10% away from its target after rounding
  # the ingredients, is left out, as is a duplicate target. Read-only.
  #
  # `exclude` (ingredient ids) leaves ingredients out of every variant, the base one included.
  #
  # Pass a recipe with its ingredients (and their products) preloaded to avoid extra queries.
  #
  # Result: `variants` (ordered by size, each with `target_kcal`, `totals`, `factor`), `error`
  # (:recipe_required, :no_ingredients) and `success?`. Each variant also has `lines` (Scale::Line:
  # ingredient, grams, pieces) for showing the ingredient list of that version.
  class KcalVariants
    FACTORS = [ 0.75, 1, 1.25, 1.5 ].map { BigDecimal(_1.to_s) }.freeze
    MAX_DEVIATION = BigDecimal("0.1")

    Variant = Data.define(:target_kcal, :totals, :factor, :lines) do
      def base? = target_kcal.nil?
      def percent = ((factor - 1) * 100).round
    end
    Result = Data.define(:variants, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(recipe:, exclude: [])
      @recipe = recipe
      @exclude = Array(exclude)
    end

    def call
      return Result.new(variants: [], error: :recipe_required) if @recipe.nil?

      ingredients = @recipe.ingredients.loaded? ? @recipe.ingredients.to_a : @recipe.ingredients.includes(:product).to_a
      ingredients = ingredients.reject { @exclude.include?(_1.id) }
      return Result.new(variants: [], error: :no_ingredients) if ingredients.empty?

      base = stored_totals(ingredients)
      variants = FACTORS.filter_map { |factor| factor == 1 ? Variant.new(nil, base, factor, stored_lines(ingredients)) : scaled(factor, base.kcal) }
      Result.new(variants: variants.uniq { _1.target_kcal }, error: nil)
    end

    private

    def scaled(factor, base_kcal)
      target = ((base_kcal * factor) / 10).round * 10
      return nil if target < 10

      result = Scale.call(recipe: @recipe, target_kcal: target, exclude: @exclude)
      return nil unless result.success? && result.deviation_kcal.abs <= target * MAX_DEVIATION

      Variant.new(target, result.totals, factor, result.lines)
    end

    def stored_lines(ingredients)
      ingredients.map do |i|
        Scale::Line.new(ingredient: i, grams: i.grams, pieces: nil, kcal: nil, protein: nil, fat: nil, carbs: nil, fiber: nil)
      end
    end

    # The recipe with its own grams, from the per-100 g values of the products.
    def stored_totals(ingredients)
      total = ->(column) { ingredients.sum(BigDecimal("0")) { |i| i.grams * (i.product.public_send(column) || 0) / 100 }.round(1) }
      Scale::Totals.new(kcal: total.(:kcal_100g), protein: total.(:protein_100g), fat: total.(:fat_100g),
                        carbs: total.(:carbs_100g), fiber: total.(:fiber_100g))
    end
  end
end
