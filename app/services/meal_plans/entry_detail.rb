module MealPlans
  # Read-only detail of one plan entry for its own screen: the recipe with the ingredient amounts
  # and the totals the entry has NOW (scaled to its `target_kcal`, or the recipe as stored when it
  # has none). For an eaten entry the amounts are what the plan would give; the numbers that were
  # really logged stay in the food log snapshot (`logged` = that entry).
  #
  # Pass an entry of the user (the controller scopes it). Result: `entry`, `recipe` (with tags,
  # steps, ingredients and products loaded), `lines` (Recipes::Scale::Line), `totals`
  # (Recipes::Scale::Totals; the stored-recipe lines carry no per-line macros), `target_kcal`, `logged`, `error` (:not_found, :product_entry (no recipe to show), :cannot_calculate) and
  # `success?`.
  class EntryDetail
    Result = Data.define(:entry, :recipe, :lines, :totals, :target_kcal, :logged, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      return failure(:not_found) if @user.nil? || @entry.nil? || @entry.user_id != @user.id
      return failure(:product_entry) if @entry.product?

      recipe = Recipe.includes(:tags, :steps, ingredients: :product).with_attached_photo.find(@entry.recipe_id)
      lines, totals = @entry.target_kcal ? scaled(recipe) : base(recipe)
      return failure(:cannot_calculate, recipe:) if totals.nil?

      Result.new(entry: @entry, recipe:, lines:, totals:, target_kcal: @entry.target_kcal, logged: @entry.food_log_entry, error: nil)
    end

    private

    # [lines, totals] or nil when the recipe cannot be calculated.
    def scaled(recipe)
      result = Recipes::Scale.call(recipe:, target_kcal: @entry.target_kcal, exclude: @entry.excluded_ingredient_ids)
      result.success? ? [ result.lines, result.totals ] : nil
    end

    def base(recipe)
      variant = Recipes::KcalVariants.call(recipe:, exclude: @entry.excluded_ingredient_ids).variants.find(&:base?)
      variant ? [ variant.lines, variant.totals ] : nil
    end

    def failure(error, recipe: nil)
      Result.new(entry: @entry, recipe:, lines: [], totals: nil, target_kcal: nil, logged: nil, error:)
    end
  end
end
