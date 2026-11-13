module MealPlans
  # "Adjust": sets the target kcal (energy of ONE portion) on all not yet eaten plan entries of
  # `user` between `from` and `to` (inclusive, at most 366 days), optionally only for one meal
  # type. The actual calculation happens later, when the meal is logged (Recipes::Scale). The pantry
  # reservations of those entries are dropped, because the meals now need different amounts.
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
      # Product entries have a fixed amount, no target.
      scope = MealPlanEntry.uneaten.where(user_id: @user.id, planned_on: from..to, product_id: nil)
      scope = scope.where(meal_type: @meal_type) if @meal_type
      ActiveRecord::Base.transaction(requires_new: true) do
        # Pantry rows first (same order as Allocate and MarkEaten). The new target changes what the
        # meals need, so their reservations are dropped; Pantry::Allocate makes new ones.
        # Reservations are dropped for every matched entry, even when the target stays the same
        # (simple and safe: the next Allocate rebuilds them).
        Pantry::Support.lock_items(@user).pluck(:id)
        ids = scope.order(:id).lock.pluck(:id)
        PantryAllocation.where(meal_plan_entry_id: ids).delete_all
        Result.new(count: MealPlanEntry.uneaten.where(id: ids).update_all(target_kcal: target, updated_at: Time.current), success: true)
      end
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
