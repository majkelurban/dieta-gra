module MealPlans
  # "Adjust": sets the target kcal (energy of ONE portion) on all not yet eaten plan entries of
  # `user` between `from` and `to` (inclusive, at most 366 days), optionally only for one meal
  # type. The actual calculation happens later, when the meal is logged (Recipes::Scale).
  #
  # Returns a MealPlans::Result with `count` of updated entries. Failures: missing user, bad
  # dates or range, bad target (Integer, Float or BigDecimal in 1..100000), unknown meal type.
  class Adjust
    MAX_DAYS = 366

    def self.call(...) = new(...).call

    def initialize(user:, from:, to:, target_kcal:, meal_type: nil)
      @user = user
      @from = from
      @to = to
      @target_kcal = target_kcal
      @meal_type = meal_type
    end

    def call
      probe = MealPlanEntry.new
      return Support.failure(probe, :user, :required) if @user.nil?

      from = FoodLog::Entries.parse_date(@from)
      to = FoodLog::Entries.parse_date(@to)
      return Support.failure(probe, :planned_on, :invalid) if from.nil? || to.nil?
      return Support.failure(probe, :base, :invalid_range) if to < from || (to - from) >= MAX_DAYS

      target = parse_target
      return Support.failure(probe, :base, :invalid_target) if target.nil?
      return Support.failure(probe, :base, :invalid_meal_type) if @meal_type && !Recipe::MEAL_TYPES.include?(@meal_type)

      # update_all without a lock is safe against MarkEaten: under READ COMMITTED the UPDATE re-checks
      # `food_log_entry_id IS NULL` on a row changed meanwhile. The lower bound of 1 kcal is stricter than
      # the model and DB checks (> 0) on purpose.
      scope = MealPlanEntry.uneaten.where(user_id: @user.id, planned_on: from..to)
      scope = scope.where(meal_type: @meal_type) if @meal_type
      Result.new(count: scope.update_all(target_kcal: target, updated_at: Time.current), success: true)
    end

    private

    def parse_target
      return nil unless @target_kcal.is_a?(Integer) || @target_kcal.is_a?(Float) || @target_kcal.is_a?(BigDecimal)
      return nil unless @target_kcal.finite?

      t = @target_kcal.to_d.round(1)
      t >= 1 && t <= 100_000 ? t : nil
    end
  end
end
