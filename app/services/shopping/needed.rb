module Shopping
  # What the not-eaten meals planned from `from` to `to` need, per product: [needs, skipped].
  # `needs` are Generate::Need (product, total grams, the entries that need it); `skipped` are entries
  # that cannot be calculated (e.g. a recipe left with no ingredients). A product entry needs its own grams.
  class Needed
    def self.call(...) = new(...).call

    def initialize(user:, from:, to:)
      @user = user
      @from = from
      @to = to
    end

    def call
      entries = @user.meal_plan_entries.uneaten.where(planned_on: @from..@to)
                     .includes(:product, :exclusions, recipe: { ingredients: :product }).ordered.to_a
      by_product = {}
      skipped = []
      entries.each do |entry|
        pairs = pairs_for(entry)
        next skipped << entry if pairs.nil?

        pairs.each do |product, grams|
          need = (by_product[product.id] ||= Generate::Need.new(product, BigDecimal("0"), []))
          need.grams += grams
          need.entries << entry unless need.entries.include?(entry)
        end
      end
      [ by_product.values, skipped ]
    end

    private

    def pairs_for(entry)
      return [ [ entry.product, entry.grams ] ] if entry.product?

      pairs, error = Pantry::Needs.for_entry(entry)
      error ? nil : pairs
    end
  end
end
