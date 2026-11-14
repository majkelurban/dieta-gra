module Shopping
  # One line to buy for a product: what is missing after the pantry, rounded up to whole packages.
  module Line
    Data = ::Data.define(:product, :quantity, :unit, :entries)

    module_function

    # nil when the pantry already covers it. Stock reserved for meals OUTSIDE the range does not count.
    def for(user:, need:, from:, to:)
      product = need.product
      item = PantryItem.find_by(user_id: user.id, product_id: product.id)
      unit = item ? item.unit : (product.counted_in_pieces && product.grams_per_piece ? "piece" : "g")
      unit = "g" if unit == "piece" && product.grams_per_piece.nil? # cannot convert, so buy by weight
      wanted = unit == "piece" ? piece_need(product, need.grams) : need.grams.ceil(2)

      missing = wanted - stock(item, from, to)
      return unless missing.positive?

      Data.new(product:, quantity: [ round_up(product, unit, missing), BigDecimal("1000000") ].min, unit:, entries: need.entries)
    end

    def piece_need(product, grams)
      weight = product.grams_per_piece
      weight && (grams / weight).ceil.to_d
    end

    def stock(item, from, to)
      return BigDecimal("0") unless item

      elsewhere = PantryAllocation.where(pantry_item_id: item.id).joins(:meal_plan_entry).merge(MealPlanEntry.uneaten)
                                  .where.not(meal_plan_entries: { planned_on: from..to }).sum(:quantity)
      [ item.quantity - elsewhere, 0 ].max
    end

    def round_up(product, unit, missing)
      package = product.packages.reject(&:variant_id).min_by(&:grams)
      size = package && (unit == "piece" ? package.pieces : package.grams)
      return missing.ceil unless size&.positive?

      (missing / size).ceil * size.to_d
    end
  end
end
