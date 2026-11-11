module Pantry
  # Shared helpers for the pantry services.
  module Support
    module_function

    def failure(item, attribute, error)
      item.errors.add(attribute, error)
      Result.new(item:, success: false)
    end

    # Reads the amount given as `grams:` or `pieces:` for the product's unit.
    # Returns [quantity, nil] or [nil, error]. Only one of the two may be given, and it has to
    # match how the product is counted. `allow_zero` is for setting a quantity.
    def quantity_for(product, grams:, pieces:, allow_zero: false)
      return [ nil, :invalid_quantity ] if grams.nil? == pieces.nil?

      return [ nil, :wrong_unit ] if product.counted_in_pieces ? !grams.nil? : !pieces.nil?

      value = grams.nil? ? pieces : grams
      return [ nil, :invalid_quantity ] unless value.is_a?(Integer) || value.is_a?(Float) || value.is_a?(BigDecimal)
      return [ nil, :invalid_quantity ] unless value.finite?

      quantity = value.to_d.round(2)
      return [ nil, :invalid_quantity ] if quantity < 0 || (quantity.zero? && !allow_zero)
      return [ nil, :too_much ] if quantity > PantryItem::MAX_QUANTITY

      [ quantity, nil ]
    end

    # Runs the block with the user's pantry row locked (re-read by id AND owner inside the lock, so a
    # row deleted by a parallel request gives :not_found instead of an exception).
    def with_locked_item(user, item)
      return failure(PantryItem.new, :base, :not_found) if user.nil? || item.nil?

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        found = PantryItem.lock.find_by(id: item.id, user_id: user.id)
        result = found ? yield(found) : failure(PantryItem.new, :base, :not_found)
        raise ActiveRecord::Rollback unless result.success?
      end
      result
    end
  end
end
