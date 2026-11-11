module FoodLog
  # Logs an eaten amount of a product (grams) as a snapshot. The product is re-read through
  # `Product.visible_to(user)` (global or the user's own). `grams` must be an Integer, Float or
  # BigDecimal in 0..100000 (parse form input in the controller). Dates as in LogRecipe;
  # `meal_type` is required.
  class LogProduct
    def self.call(...) = new(...).call

    def initialize(user:, product:, grams:, meal_type:, eaten_on: nil)
      @user = user
      @product = product
      @grams = grams
      @meal_type = meal_type
      @eaten_on = eaten_on
    end

    def call
      entry = FoodLogEntry.new(kind: "product", meal_type: @meal_type)
      return Entries.failure(entry, :user, :required) if @user.nil?
      return Entries.failure(entry, :product, :required) if @product.nil?

      g = parse_grams
      return Entries.failure(entry, :grams, :invalid) if g.nil?

      date, date_error = Entries.resolve_date(@user, @eaten_on)
      return Entries.date_failure(entry, date, date_error) if date_error

      product = Product.visible_to(@user).find_by(id: @product.id)
      return Entries.failure(entry, :base, :not_visible) if product.nil?

      per = ->(v) { ((v || 0) * g / 100).round(1) }
      entry.assign_attributes(user: @user, product:, name: product.name, grams: g, eaten_on: date,
                              kcal: per.(product.kcal_100g), protein: per.(product.protein_100g),
                              fat: per.(product.fat_100g), carbs: per.(product.carbs_100g), fiber: per.(product.fiber_100g))
      Entries.save(entry)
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
