module MealPlans
  # Plans an amount of a product (grams) on a day in a slot, e.g. "2 eggs tomorrow for breakfast".
  # The product is re-read through `Product.visible_to(user)`. `planned_on` is required (Date or ISO 8601
  # string) and must be a day the plan can show; any day in that range works, past or future.
  # `grams` is an Integer, Float or BigDecimal in 0..100000 (parse form input in the controller).
  # The entry goes to the end of the slot. It has no target kcal: a product amount is fixed.
  # Eating it (MealPlans::MarkEaten) logs it through FoodLog::LogProduct.
  #
  # Returns a MealPlans::Result with `entry` and `overdue` (as AddEntry). Failures: missing user or
  # product, invisible product, bad date, bad amount, unknown meal type.
  class AddProductEntry
    def self.call(...) = new(...).call

    def initialize(user:, product:, grams:, planned_on:, meal_type:, source: "manual")
      @user = user
      @product = product
      @grams = grams
      @planned_on = planned_on
      @meal_type = meal_type
      @source = source
    end

    def call
      entry = MealPlanEntry.new(source: @source, meal_type: @meal_type)
      return Support.failure(entry, :user, :required) if @user.nil?
      return Support.failure(entry, :product, :required) if @product.nil?
      return Support.failure(entry, :base, :invalid_meal_type) unless Recipe::MEAL_TYPES.include?(@meal_type)

      date = FoodLog::Entries.parse_date(@planned_on)
      today = FoodLog::Entries.today_for(@user)
      return Support.failure(entry, :planned_on, :invalid) if date.nil? || !Support.plannable?(date, today)

      grams = parse_grams
      return Support.failure(entry, :grams, :invalid) if grams.nil?

      product = Product.visible_to(@user).find_by(id: @product.id)
      return Support.failure(entry, :base, :not_visible) if product.nil?

      entry.assign_attributes(user_id: @user.id, product:, grams:, planned_on: date)
      saved = ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_slot(@user, date, @meal_type)
        last = MealPlanEntry.where(user_id: @user.id, planned_on: date, meal_type: @meal_type).maximum(:position)
        entry.position = last ? last + 1 : 0
        entry.save
      end
      Result.new(entry:, overdue: saved && date >= today ? Overdue.call(user: @user).entries : [], success: saved)
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(entry, :base, :no_longer_exists)
    end

    private

    def parse_grams
      return nil unless @grams.is_a?(Integer) || @grams.is_a?(Float) || @grams.is_a?(BigDecimal)
      return nil unless @grams.finite?

      g = @grams.to_d.round(2)
      g.positive? && g <= 100_000 ? g : nil
    end
  end
end
