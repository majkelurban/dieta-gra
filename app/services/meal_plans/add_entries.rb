module MealPlans
  # Plans one recipe in the same slot (meal type) on several consecutive days: "dinner on Monday,
  # for 3 days". `from` is a Date or ISO 8601 string, `days` an Integer from 1 to 14 (the caller
  # converts request params, e.g. with Integer(value, exception: false)).
  #
  # Two steps, so the UI can warn first:
  # - `replace: false` (default): when some of the days already have a NOT eaten entry in that slot,
  #   nothing is saved and the result lists them in `conflicts` ([[date, [entries]], ...]); the
  #   UI asks "they will be replaced, continue?". With no conflicts it saves right away.
  # - `replace: true`: the not eaten entries of the slot on those days are removed (their pantry
  #   reservations go with them, listed in `removed`) and the new ones are added. Pass the ids the
  #   user saw as `confirmed_ids`: if other entries would be removed (they appeared in between),
  #   nothing is saved and the fresh `conflicts` come back for another confirmation.
  # A day whose slot has ANY eaten entry is never touched: it is skipped and listed in `skipped`,
  # since eaten entries link to the food log.
  #
  # Snacks are different: any number of them fit in a day, so for the snack slot (or with
  # `append: true`) the entries are simply added next to what is there. No conflicts, nothing is
  # replaced, and days with eaten entries are not skipped. `append: false` forces the replace flow.
  #
  # All or nothing: one transaction under the per-user lock shared with Generate. With `replace`
  # the pantry rows and then the entries (by id) are locked first, the order used everywhere else.
  # If any day fails nothing changes: :add_failed (`failed` = [date, messages]) or :remove_failed.
  # New reservations are made by the next Pantry::Allocate (as after any plan change).
  #
  # Result: `entries` (created), `removed`, `conflicts`, `skipped`, `failed`, `overdue` (as in
  # AddEntry) and `error` (:user_required, :recipe_required, :recipe_not_visible, :invalid_date,
  # :invalid_days, :invalid_meal_type, :invalid_target, :add_failed, :remove_failed).
  # `success?` means no error AND nothing waits for confirmation: check `needs_confirmation?`
  # before treating `!success?` as an error. When every day is skipped, `entries` is empty.
  class AddEntries
    MAX_DAYS = 14

    Result = Data.define(:entries, :removed, :conflicts, :skipped, :failed, :overdue, :error) do
      def needs_confirmation? = error.nil? && conflicts.any?
      def success? = error.nil? && conflicts.empty?
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, from:, days: 1, meal_type: nil, target_kcal: nil, replace: false, confirmed_ids: nil, append: nil)
      @user = user
      @recipe = recipe
      @from = from
      @days = days
      @meal_type = meal_type
      @target_kcal = target_kcal
      @replace = replace
      @confirmed_ids = confirmed_ids
      @append = append
    end

    def call
      return failure(:user_required) if @user.nil?
      return failure(:recipe_required) if @recipe.nil?

      from = FoodLog::Entries.parse_date(@from)
      return failure(:invalid_date) if from.nil?
      return failure(:invalid_days) unless @days.is_a?(Integer) && @days.between?(1, MAX_DAYS)
      return failure(:invalid_date) unless plannable_range?(from)

      meal_type = @meal_type || @recipe.meal_type
      return failure(:invalid_meal_type) unless Recipe::MEAL_TYPES.include?(meal_type)
      return failure(:invalid_target) unless @target_kcal.nil? || Support.valid_target?(@target_kcal)
      return failure(:recipe_not_visible) unless Recipe.visible_to(@user).exists?(id: @recipe.id)

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_user(@user)
        result = run((from...(from + @days)).to_a, meal_type)
        raise ActiveRecord::Rollback unless result.success?
      end
      result
    end

    private

    # The first and the last day must be days the plan can show (see Support.plannable?).
    def plannable_range?(from)
      today = FoodLog::Entries.today_for(@user)
      Support.plannable?(from, today) && Support.plannable?(from + (@days - 1), today)
    rescue Date::Error
      false
    end

    def run(dates, meal_type)
      append = @append.nil? ? meal_type == "snack" : @append
      return add(dates, meal_type, [], []) if append

      existing = read_slot(dates, meal_type).group_by(&:planned_on)
      skipped = dates.select { |d| existing[d]&.any?(&:eaten?) }
      free = dates - skipped
      conflicts = free.filter_map { |d| [ d, existing[d].sort_by(&:position) ] if existing[d]&.any? }
      return build(conflicts:, skipped:) if conflicts.any? && (!@replace || unconfirmed?(conflicts))

      removed = remove(conflicts, skipped)
      return removed if removed.is_a?(Result)

      add(free, meal_type, skipped, removed)
    end

    # Replacing locks the pantry rows first and then the entries by id, like Allocate, MarkEaten
    # and Adjust, so nothing can be eaten or recalculated halfway through.
    def read_slot(dates, meal_type)
      # Planned products share a slot with a meal; only meals conflict with a meal.
      scope = MealPlanEntry.where(user_id: @user.id, meal_type:, planned_on: dates, product_id: nil).order(:id).preload(:recipe)
      return scope.to_a unless @replace

      Pantry::Support.lock_items(@user).pluck(:id)
      scope.lock.to_a
    end

    def unconfirmed?(conflicts)
      return false if @confirmed_ids.nil?

      (conflicts.flat_map { |_, entries| entries.map(&:id) } - Array(@confirmed_ids)).any?
    end

    def remove(conflicts, skipped)
      removed = []
      conflicts.each do |_, entries|
        entries.each do |entry|
          res = RemoveEntry.call(user: @user, entry:)
          return build(skipped:, failed: [ entry.planned_on, res.entry.errors.full_messages ], error: :remove_failed) unless res.success?

          removed << entry
        end
      end
      removed
    end

    def add(dates, meal_type, skipped, removed)
      entries = []
      overdue = []
      dates.each do |date|
        res = AddEntry.call(user: @user, recipe: @recipe, planned_on: date, meal_type:, target_kcal: @target_kcal&.to_d)
        return build(skipped:, failed: [ date, res.entry.errors.full_messages ], error: :add_failed) unless res.success?

        entries << res.entry
        overdue = res.overdue if overdue.empty?
      end
      build(entries:, removed:, skipped:, overdue:)
    end

    def build(entries: [], removed: [], conflicts: [], skipped: [], failed: nil, overdue: [], error: nil)
      Result.new(entries:, removed:, conflicts:, skipped:, failed:, overdue:, error:)
    end

    def failure(error) = build(error:)
  end
end
