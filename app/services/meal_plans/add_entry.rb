module MealPlans
  # Plans a recipe on a day in a slot. The recipe is re-read through `Recipe.visible_to(user)`.
  # `planned_on` is required (Date or ISO 8601 string): any day, past or future.
  # `meal_type` defaults to the recipe's; the entry goes to the end of that slot. `target_kcal`
  # (energy of one portion) is optional. `source` is manual, creator_plan or auto.
  #
  # Returns a MealPlans::Result with `entry` and `overdue` (up to 50 earlier unmarked entries, when
  # the new entry is for today or later; the caller asks the user what to do with them). Failures: missing user or recipe, invisible or deleted
  # recipe, bad date, validation errors.
  class AddEntry
    MAX_OVERDUE = 50

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, planned_on:, meal_type: nil, source: "manual", target_kcal: nil)
      @user = user
      @recipe = recipe
      @planned_on = planned_on
      @meal_type = meal_type
      @source = source
      @target_kcal = target_kcal
    end

    def call
      entry = MealPlanEntry.new(source: @source, meal_type: @meal_type || @recipe&.meal_type)
      return Support.failure(entry, :user, :required) if @user.nil?
      return Support.failure(entry, :recipe, :required) if @recipe.nil?

      meal_type = @meal_type || @recipe.meal_type
      return Support.failure(entry, :base, :invalid_meal_type) unless Recipe::MEAL_TYPES.include?(meal_type)

      date = FoodLog::Entries.parse_date(@planned_on)
      return Support.failure(entry, :planned_on, :invalid) if date.nil?

      recipe = Recipe.visible_to(@user).find_by(id: @recipe.id)
      return Support.failure(entry, :base, :not_visible) if recipe.nil?

      entry.assign_attributes(user_id: @user.id, recipe:, planned_on: date, meal_type:, target_kcal: @target_kcal)
      saved = ActiveRecord::Base.transaction(requires_new: true) do
        # Serialises adds to one slot, so two quick clicks never get the same position.
        lock_slot(date, meal_type)
        last = MealPlanEntry.where(user_id: @user.id, planned_on: date, meal_type:).maximum(:position)
        entry.position = last ? last + 1 : 0
        entry.save
      end
      Result.new(entry:, overdue: saved ? overdue_entries(entry) : [], success: saved)
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(entry, :base, :no_longer_exists)
    end

    private

    # Earlier entries the user never marked as eaten. Asked about whenever a meal is planned for
    # today or later, so the pantry is not left reserving food that was (or was not) eaten. Nothing
    # is changed here (oldest first, so a long backlog is worked through from the start): the user decides per entry (MarkEaten, RemoveEntry or Pantry::Release).
    def overdue_entries(entry)
      today = FoodLog::Entries.today_for(@user)
      return [] if entry.planned_on < today

      MealPlanEntry.uneaten.where(user_id: @user.id).where(planned_on: ...today).ordered.includes(:recipe).limit(MAX_OVERDUE).to_a
    end

    def lock_slot(date, meal_type)
      key = "meal_plan:#{@user.id}:#{date}:#{meal_type}"
      sql = MealPlanEntry.sanitize_sql([ "SELECT pg_advisory_xact_lock(hashtextextended(?, 0))", key ])
      MealPlanEntry.connection.select_value(sql)
    end
  end
end
