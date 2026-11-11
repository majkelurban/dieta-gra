module Pantry
  # Shared helpers for the pantry services.
  module Support
    module_function

    def failure(item, attribute, error)
      item.errors.add(attribute, error)
      Result.new(item:, success: false)
    end

    # Reads the amount given as `grams:` or `pieces:` for a row unit ("g" or "piece").
    # Returns [quantity, nil] or [nil, error]. Only one of the two may be given, and it has to
    # match the unit. `allow_zero` is for setting a quantity. Numbers only (a controller has to
    # convert params).
    def quantity_for(unit, grams:, pieces:, allow_zero: false)
      return [ nil, :invalid_quantity ] if grams.nil? == pieces.nil?

      return [ nil, :wrong_unit ] if unit == "piece" ? !grams.nil? : !pieces.nil?

      value = grams.nil? ? pieces : grams
      return [ nil, :invalid_quantity ] unless value.is_a?(Integer) || value.is_a?(Float) || value.is_a?(BigDecimal)
      return [ nil, :invalid_quantity ] unless value.finite?

      quantity = value.to_d.round(2)
      return [ nil, :invalid_quantity ] if quantity < 0 || (quantity.zero? && !allow_zero)
      return [ nil, :too_much ] if quantity > PantryItem::MAX_QUANTITY

      [ quantity, nil ]
    end

    # Locks all pantry rows of the user (in id order, so two callers cannot deadlock). Allocation
    # services take this first, so they are serialised per user and against stock changes.
    def lock_items(user) = PantryItem.lock.where(user_id: user.id).order(:id)

    # nil or blank means "leave as is"; otherwise a Date or ISO 8601 string, or :invalid.
    def parse_expiry(value)
      return nil if value.nil? || (value.is_a?(String) && value.strip.empty?)

      FoodLog::Entries.parse_date(value) || :invalid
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
