module MealPlans
  # Read-only view of one day for the Plan screen: the day's plan entries grouped by slot (meal
  # type, in the order of the day), what is still planned, what was eaten and the user's goals.
  # Nothing is stored; it is always computed.
  #
  # `date` defaults to today in the user's time zone (Date or ISO 8601 string); any valid day can
  # be viewed. Each item carries the entry and its `macros` (nil when the recipe cannot be
  # calculated): the stored snapshot for an eaten entry, otherwise the recipe scaled to the
  # entry's `target_kcal` (or the recipe as stored when there is no target); a product entry gives the
  # product's macros for its grams.
  #
  # Result: `date`, `today`, `slots` (hash meal_type => items, all four slots always present),
  # `extras` (hash meal_type => food log entries eaten on their own, without a plan entry, e.g. a logged
  # product), `planned` (macros of the entries not eaten yet), `eaten` (FoodLog::DailySummary result),
  # `goals`, `error` and `success?`. Failures: missing user (:user_required), bad date (:invalid_date).
  class DayView
    Macros = Data.define(:kcal, :protein, :fat, :carbs)
    Item = Data.define(:entry, :macros) do
      def eaten? = entry.eaten?
    end
    Result = Data.define(:date, :today, :slots, :extras, :planned, :eaten, :goals, :error) do
      def success? = error.nil?
      def future? = date > today
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: nil)
      @user = user
      @date = date
    end

    def call
      return failure(:user_required) if @user.nil?

      today = FoodLog::Entries.today_for(@user)
      date = @date.nil? ? today : FoodLog::Entries.parse_date(@date)
      return failure(:invalid_date) if date.nil? || !Support.plannable?(date, today)

      entries = @user.meal_plan_entries.for_day(date).ordered
                     .includes(:food_log_entry, :exclusions, :product, recipe: { ingredients: :product }).to_a
      items = entries.map { |e| Item.new(entry: e, macros: macros_for(e)) }
      slots = Recipe::MEAL_TYPES.index_with { |meal| items.select { _1.entry.meal_type == meal } }
      eaten = FoodLog::DailySummary.call(user: @user, date:)

      Result.new(date:, today:, slots:, extras: extras_for(date), planned: sum(items.reject(&:eaten?)), eaten:, goals: eaten.goals, error: nil)
    end

    private

    # Food log entries of the day that no plan entry points to (a product or recipe logged on its own).
    def extras_for(date)
      planned_logs = MealPlanEntry.where(user_id: @user.id).where.not(food_log_entry_id: nil).select(:food_log_entry_id)
      logged = FoodLogEntry.where(user_id: @user.id, eaten_on: date).where.not(id: planned_logs).order(:created_at, :id).to_a
      Recipe::MEAL_TYPES.index_with { |meal| logged.select { _1.meal_type == meal } }
    end

    def macros_for(entry)
      return from_log(entry.food_log_entry) if entry.eaten?
      return of_product(entry.product, entry.grams) if entry.product?

      entry.target_kcal ? scaled(entry) : stored(entry.recipe, entry.excluded_ingredient_ids)
    end

    # A product amount: per-100 g values times grams.
    def of_product(product, grams)
      per = ->(column) { ((product.public_send(column) || 0) * grams / 100).round(1) }
      Macros.new(kcal: per.(:kcal_100g), protein: per.(:protein_100g), fat: per.(:fat_100g), carbs: per.(:carbs_100g))
    end

    def from_log(log) = Macros.new(kcal: log.kcal, protein: log.protein, fat: log.fat, carbs: log.carbs)

    def scaled(entry)
      result = Recipes::Scale.call(recipe: entry.recipe, target_kcal: entry.target_kcal, exclude: entry.excluded_ingredient_ids)
      return nil unless result.success?

      t = result.totals
      Macros.new(kcal: t.kcal, protein: t.protein, fat: t.fat, carbs: t.carbs)
    end

    # The recipe with its own grams (no target): per-100 g values of the products.
    def stored(recipe, excluded = [])
      lines = recipe.ingredients.to_a.reject { excluded.include?(_1.id) }
      return nil if lines.empty?

      total = ->(column) { lines.sum(BigDecimal("0")) { |l| l.grams * l.product.public_send(column) / 100 }.round(1) }
      Macros.new(kcal: total.(:kcal_100g), protein: total.(:protein_100g), fat: total.(:fat_100g), carbs: total.(:carbs_100g))
    end

    def sum(items)
      list = items.filter_map(&:macros)
      Macros.new(**Macros.members.index_with { |m| list.sum(BigDecimal("0")) { |x| x.public_send(m) } })
    end

    def failure(error)
      Result.new(date: nil, today: nil, slots: {}, extras: {}, planned: nil, eaten: nil, goals: nil, error:)
    end
  end
end
