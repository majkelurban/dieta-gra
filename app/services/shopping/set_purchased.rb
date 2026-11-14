module Shopping
  # Records how much of a ticked item was really bought (e.g. 120 g cheese for a 60 g need); nil clears it.
  # Only on an open list of the user. Result is Shopping::AddItem::Result (error :user_required, :not_found, :closed, :invalid).
  class SetPurchased
    def self.call(...) = new(...).call

    def initialize(user:, item_id:, quantity:, expires_on: nil)
      @user = user
      @item_id = item_id
      @quantity = quantity
      @expires_on = expires_on
    end

    def call
      return AddItem::Result.new(item: nil, error: :user_required) if @user.nil?

      item = ShoppingListItem.joins(:shopping_list).where(shopping_lists: { user_id: @user.id }).find_by(id: @item_id)
      return AddItem::Result.new(item: nil, error: :not_found) if item.nil?

      item.shopping_list.with_lock do
        return AddItem::Result.new(item:, error: :closed) unless item.shopping_list.open?

        item.bought_quantity = @quantity
        item.expires_on = @expires_on
        return AddItem::Result.new(item:, error: :invalid) unless item.valid?

        ok = ActiveRecord::Base.transaction { (item.save && SyncPantry.call(user: @user, item:)) || raise(ActiveRecord::Rollback) }
        ok ? AddItem::Result.new(item:, error: nil) : AddItem::Result.new(item: item.reload, error: :pantry_failed)
      end
    end
  end
end
