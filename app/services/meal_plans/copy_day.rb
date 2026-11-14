module MealPlans
  # Copies the plan entries of one day into another ("same as yesterday"): recipes keep their kcal
  # variant, products keep their grams. `from` and `to` are Dates or ISO 8601 strings (different days,
  # both plannable); `meal_types` limits the slots (default all four). Everything is copied as NOT
  # eaten, whatever the state of the source.
  #
  # A slot that already has any entry on the target day is left alone and listed in `skipped`
  # (nothing is replaced). A recipe or product that is no longer visible to the user is skipped
  # silently. All or nothing: one transaction under the per-user lock shared with Generate.
  #
  # Result: `entries` (created), `skipped` (meal types), `error` and `success?`. Failures:
  # :user_required, :invalid_date, :same_day, :invalid_meal_type, :copy_failed.
  class CopyDay
    Result = Data.define(:entries, :skipped, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, from:, to:, meal_types: nil)
      @user = user
      @from = from
      @to = to
      @meal_types = meal_types
    end

    def call
      return failure(:user_required) if @user.nil?

      from = FoodLog::Entries.parse_date(@from)
      to = FoodLog::Entries.parse_date(@to)
      today = FoodLog::Entries.today_for(@user)
      return failure(:invalid_date) if from.nil? || to.nil? || !Support.plannable?(from, today) || !Support.plannable?(to, today)
      return failure(:same_day) if from == to

      types = @meal_types.nil? ? Recipe::MEAL_TYPES : Array(@meal_types)
      return failure(:invalid_meal_type) unless types.all? { Recipe::MEAL_TYPES.include?(_1) } && types.any?

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_user(@user)
        result = copy(from, to, types.uniq)
        raise ActiveRecord::Rollback unless result.success?
      end
      result
    end

    private

    def copy(from, to, types)
      taken = MealPlanEntry.where(user_id: @user.id, planned_on: to, meal_type: types).distinct.pluck(:meal_type)
      sources = MealPlanEntry.where(user_id: @user.id, planned_on: from, meal_type: types - taken)
                             .ordered.includes(:exclusions, :recipe, :product).to_a
      created = []
      sources.each do |src|
        res = add(src, to)
        next if res.nil?
        return Result.new(entries: [], skipped: taken, error: :copy_failed) unless res.success?

        carry_exclusions(src, res.entry)
        created << res.entry
      end
      Result.new(entries: created, skipped: taken, error: nil)
    end

    # Keeps "no onion" on the copy (only ingredients the recipe still has).
    def carry_exclusions(src, copy)
      return if src.product?

      ids = src.excluded_ingredient_ids & RecipeIngredient.where(recipe_id: src.recipe_id).pluck(:id)
      ids.each { copy.exclusions.create!(recipe_ingredient_id: _1) }
    end

    # nil when the source is no longer visible to the user.
    def add(src, to)
      if src.product?
        return nil unless Product.visible_to(@user).exists?(id: src.product_id)

        AddProductEntry.call(user: @user, product: src.product, grams: src.grams, planned_on: to, meal_type: src.meal_type)
      else
        return nil unless Recipe.visible_to(@user).exists?(id: src.recipe_id)

        AddEntry.call(user: @user, recipe: src.recipe, planned_on: to, meal_type: src.meal_type, target_kcal: src.target_kcal)
      end
    end

    def failure(error) = Result.new(entries: [], skipped: [], error:)
  end
end
