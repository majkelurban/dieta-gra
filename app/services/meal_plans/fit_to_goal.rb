module MealPlans
  # "Fit to goal": recalculates the CHOSEN, not yet eaten entries of one day so that the whole day
  # lands on the user's calorie goal.
  #
  #   budget = goal - eaten - (not eaten entries that were NOT chosen, as they are now)
  #
  # The budget is split between the chosen entries in proportion to their current energy, so a big
  # dinner stays bigger than a breakfast. Each new target is rounded to 5 kcal and checked with
  # Recipes::Scale; the stored value is the target (energy of ONE portion), as everywhere else.
  # Eaten entries and entries that were not chosen are never changed.
  #
  # `apply: false` (default) only calculates, for a preview. `apply: true` saves in one
  # transaction under the per-user lock: the entries are locked and re-read first, the new targets
  # are computed from that fresh state, and their pantry reservations are dropped (the next
  # Pantry::Allocate makes new ones), as in Adjust. All or nothing.
  #
  # `date` is a Date or ISO 8601 string within the plannable range; `entry_ids` are ids of this
  # user's not eaten entries on that day.
  #
  # Result: `rows` (Row: entry, from_kcal, to_kcal, actual_kcal = what Scale really gives),
  # `goal`, `eaten`, `fixed`, `budget`, `day_total` (eaten + fixed + actual), `saved` and `error`:
  # :user_required, :invalid_date, :no_goal, :no_entries (nothing chosen), :not_found (an id is not a
  # not eaten entry of that day), :no_budget (nothing left for the chosen ones), :cannot_calculate
  # (`failed_entry` cannot be calculated) and :cannot_scale (`failed_entry` does not work at its
  # new target).
  class FitToGoal
    STEP = 5

    Row = Data.define(:entry, :from_kcal, :to_kcal, :actual_kcal)
    Result = Data.define(:rows, :goal, :eaten, :fixed, :budget, :day_total, :saved, :failed_entry, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, date:, entry_ids:, apply: false)
      @user = user
      @date = date
      @entry_ids = Array(entry_ids).map(&:to_s).uniq
      @apply = apply
    end

    def call
      return failure(:user_required) if @user.nil?

      date = FoodLog::Entries.parse_date(@date)
      today = FoodLog::Entries.today_for(@user)
      return failure(:invalid_date) if date.nil? || !Support.plannable?(date, today)
      return failure(:no_entries) if @entry_ids.empty?

      @apply ? apply(date) : compute(date)
    end

    private

    def apply(date)
      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_user(@user)
        Pantry::Support.lock_items(@user).pluck(:id)
        MealPlanEntry.uneaten.where(user_id: @user.id, id: @entry_ids).order(:id).lock.pluck(:id)
        result = compute(date)
        raise ActiveRecord::Rollback unless result.success?

        save(result.rows)
        result = result.with(saved: true)
      end
      result
    end

    def save(rows)
      now = Time.current
      rows.each { |row| MealPlanEntry.where(id: row.entry.id).update_all(target_kcal: row.to_kcal, updated_at: now) }
      PantryAllocation.where(meal_plan_entry_id: rows.map { _1.entry.id }).delete_all
    end

    def compute(date)
      goal = UserGoal.find_by(user_id: @user.id)&.calorie_goal
      return failure(:no_goal) if goal.nil?

      entries = @user.meal_plan_entries.uneaten.for_day(date).ordered.includes(recipe: { ingredients: :product }).to_a
      chosen = entries.select { @entry_ids.include?(_1.id.to_s) }
      return failure(:not_found) if chosen.size != @entry_ids.size

      eaten = FoodLog::DailySummary.call(user: @user, date:).totals.kcal
      fixed = (entries - chosen).sum(BigDecimal("0")) { current_kcal(_1) || 0 }
      budget = goal - eaten - fixed
      return failure(:no_budget, goal:, eaten:, fixed:, budget:) unless budget.positive?

      build(chosen, goal:, eaten:, fixed:, budget:)
    end

    def build(chosen, goal:, eaten:, fixed:, budget:)
      current = chosen.to_h { [ _1, current_kcal(_1) ] }
      bad = current.find { |_, kcal| kcal.nil? || !kcal.positive? }
      return failure(:cannot_calculate, goal:, eaten:, fixed:, budget:, failed_entry: bad.first) if bad

      total = current.values.sum
      rows = []
      current.each do |entry, kcal|
        target = [ ((budget * kcal / total) / STEP).round * STEP, STEP ].max
        scaled = Recipes::Scale.call(recipe: entry.recipe, target_kcal: target)
        return failure(:cannot_scale, goal:, eaten:, fixed:, budget:, failed_entry: entry) unless scaled.success?

        rows << Row.new(entry:, from_kcal: kcal.round, to_kcal: target, actual_kcal: scaled.totals.kcal)
      end
      Result.new(rows:, goal:, eaten:, fixed:, budget:, day_total: eaten + fixed + rows.sum(BigDecimal("0")) { _1.actual_kcal },
                 saved: false, failed_entry: nil, error: nil)
    end

    # What the entry gives now: its target calculated by Scale, or the recipe as stored. nil when
    # it cannot be calculated.
    def current_kcal(entry)
      if entry.target_kcal
        result = Recipes::Scale.call(recipe: entry.recipe, target_kcal: entry.target_kcal)
        result.success? ? result.totals.kcal : nil
      else
        Recipes::KcalVariants.call(recipe: entry.recipe).variants.find(&:base?)&.totals&.kcal
      end
    end

    def failure(error, goal: nil, eaten: nil, fixed: nil, budget: nil, failed_entry: nil)
      Result.new(rows: [], goal:, eaten:, fixed:, budget:, day_total: nil, saved: false, failed_entry:, error:)
    end
  end
end
