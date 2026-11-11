module FoodLog
  # Logs an eaten amount of a product (grams) as a snapshot. The product must be global or the
  # user's own. Date rules and defaults are the same as in LogRecipe; `meal_type` is required.
  class LogProduct
    Result = LogRecipe::Result

    def self.call(...) = new(...).call

    def initialize(user:, product:, grams:, meal_type:, eaten_on: nil)
      @user = user
      @product = product
      @grams = grams
      @meal_type = meal_type
      @eaten_on = eaten_on
    end

    def call
      entry = FoodLogEntry.new(kind: "product", meal_type: @meal_type, grams: @grams)
      return Entries.fail(entry, :user, :required) if @user.nil?
      return Entries.fail(entry, :product, :required) if @product.nil?
      return Entries.fail(entry, :base, :not_visible) unless Product.visible_to(@user).exists?(@product.id)

      g = @grams.is_a?(Numeric) ? @grams.to_d : nil
      return Entries.fail(entry, :grams, :invalid) unless g&.positive? && g <= 100_000

      per = ->(v) { ((v || 0) * g / 100).round(1) }
      entry.assign_attributes(user: @user, product: @product, name: @product.name, grams: g,
                              kcal: per.(@product.kcal_100g), protein: per.(@product.protein_100g),
                              fat: per.(@product.fat_100g), carbs: per.(@product.carbs_100g), fiber: per.(@product.fiber_100g))
      Entries.save(entry, @user, @eaten_on)
    end
  end
end
