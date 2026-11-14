module Shopping
  # Keeps the pantry in step with one list item: a ticked item with a product has its bought amount (or the planned
  # one) in the pantry, an unticked one has nothing. The item remembers what it already put there
  # (stocked_quantity/stocked_expires_on), so saving again adds only the difference and never duplicates.
  # Manual items and items without a product or amount are not stocked. Call inside a transaction; returns true/false.
  class SyncPantry
    def self.call(...) = new(...).call

    def initialize(user:, item:)
      @user = user
      @item = item
    end

    def call
      item = @item
      return true if item.product.nil?

      target = item.bought ? (item.purchased_quantity || 0) : 0
      return true if target == item.stocked_quantity && item.expires_on == item.stocked_expires_on

      take_back(item) && put(item, target) && item.update(stocked_quantity: target, stocked_expires_on: (item.expires_on if target.positive?))
    end

    private

    def take_back(item)
      return true unless item.stocked_quantity.positive?

      batch = PantryItem.lock.find_by(user_id: @user.id, product_id: item.product_id, expires_on: item.stocked_expires_on)
      return true if batch.nil?

      left = [ batch.quantity - item.stocked_quantity, 0 ].max
      return batch.destroy.destroyed? if left.zero? && !batch.allocations.exists?

      batch.update(quantity: left)
    end

    def put(item, target)
      return true unless target.positive?

      result = Pantry::AddItem.call(user: @user, product: item.product, expires_on: item.expires_on,
                                    **(item.unit == "piece" ? { pieces: target } : { grams: target }))
      result.success?
    end
  end
end
