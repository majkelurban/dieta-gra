module MealPlans
  # Plans one recipe in the same slot (meal type) on several consecutive days: "dinner on Monday,
  # for 3 days". `from` is a Date or ISO 8601 string, `days` an Integer from 1 to 14.
  #
  # Two steps, so the UI can warn first:
  # - `replace: false` (default): when some of the days already have a NOT eaten entry in that slot,
  #   nothing is saved and the result lists them in `conflicts` ([[date, [entries]], ...]); the
  #   UI asks "they will be replaced, continue?". With no conflicts it saves right away.
  # - `replace: true`: the not eaten entries of the slot on those days are removed (their pantry
  #   reservations go with them) and the new ones are added.
  # Days whose slot already has an EATEN entry are never touched: they are skipped and listed in
  # `skipped` (dates), since eaten entries link to the food log.
  #
  # All or nothing: one transaction under the same per-user lock as MealPlans::Generate. If any
  # day fails, nothing changes and the error is :add_failed (`failed` = [date, messages]).
  # New reservations are made by the next Pantry::Allocate (as after any plan change).
  #
  # Result: `entries` (created), `conflicts`, `skipped`, `failed`, `overdue` (as in AddEntry) and
  # `error` (:user_required, :recipe_required, :invalid_date, :invalid_days, :invalid_meal_type,
  # :add_failed, :remove_failed). `success?` is true when nothing went wrong AND there are no
  # conflicts waiting for confirmation (`needs_confirmation?`).
  class AddEntries
    MAX_DAYS = 14

    Result = Data.define(:entries, :conflicts, :skipped, :failed, :overdue, :error) do
      def needs_confirmation? = error.nil? && conflicts.any?
      def success? = error.nil? && conflicts.empty?
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, from:, days: 1, meal_type: nil, target_kcal: nil, replace: false)
      @user = user
      @recipe = recipe
      @from = from
      @days = days
      @meal_type = meal_type
      @target_kcal = target_kcal
      @replace = replace
    end

    def call
      return failure(:user_required) if @user.nil?
      return failure(:recipe_required) if @recipe.nil?

      from = FoodLog::Entries.parse_date(@from)
      return failure(:invalid_date) if from.nil?
      return failure(:invalid_days) unless @days.is_a?(Integer) && @days.between?(1, MAX_DAYS)

      meal_type = @meal_type || @recipe.meal_type
      return failure(:invalid_meal_type) unless Recipe::MEAL_TYPES.include?(meal_type)

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        lock_user
        result = run((from...(from + @days)).to_a, meal_type)
        raise ActiveRecord::Rollback unless result.success?
      end
      result
    end

    private

    def run(dates, meal_type)
      existing = MealPlanEntry.where(user_id: @user.id, meal_type:, planned_on: dates).to_a.group_by(&:planned_on)
      skipped = dates.select { |d| existing[d]&.any?(&:eaten?) }
      free = dates - skipped
      conflicts = free.filter_map { |d| [ d, existing[d] ] if existing[d]&.any? }
      return build(conflicts:, skipped:) if conflicts.any? && !@replace

      conflicts.each do |_, entries|
        entries.each do |entry|
          res = RemoveEntry.call(user: @user, entry:)
          return build(skipped:, error: :remove_failed) unless res.success?
        end
      end
      add(free, meal_type, skipped)
    end

    def add(dates, meal_type, skipped)
      entries = []
      overdue = nil
      dates.each do |date|
        res = AddEntry.call(user: @user, recipe: @recipe, planned_on: date, meal_type:, target_kcal: @target_kcal)
        return build(skipped:, failed: [ date, res.entry.errors.full_messages ], error: :add_failed) unless res.success?

        entries << res.entry
        overdue ||= res.overdue
      end
      build(entries:, skipped:, overdue: overdue || [])
    end

    def build(entries: [], conflicts: [], skipped: [], failed: nil, overdue: [], error: nil)
      Result.new(entries:, conflicts:, skipped:, failed:, overdue:, error:)
    end

    def failure(error) = build(error:)

    def lock_user
      sql = MealPlanEntry.sanitize_sql([ "SELECT pg_advisory_xact_lock(hashtextextended(?, 0))", "meal_plan_generate:#{@user.id}" ])
      MealPlanEntry.connection.select_value(sql)
    end
  end
end
