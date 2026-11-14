module Shopping
  # Ticks or unticks one item of an OPEN list of the user. `bought:` true/false, or nil to flip it.
  # Returns Shopping::AddItem::Result (item, error :user_required, :not_found, :closed).
  class ToggleBought
    def self.call(...) = new(...).call

    def initialize(user:, item_id:, bought: nil)
      @user = user
      @item_id = item_id
      @bought = bought
    end

    def call
      return AddItem::Result.new(item: nil, error: :user_required) if @user.nil?

      item = ShoppingListItem.joins(:shopping_list).where(shopping_lists: { user_id: @user.id }).find_by(id: @item_id)
      return AddItem::Result.new(item: nil, error: :not_found) if item.nil?
      item.shopping_list.with_lock do
        return AddItem::Result.new(item:, error: :closed) unless item.shopping_list.open?

        item = ShoppingListItem.find_by(id: item.id)
        return AddItem::Result.new(item: nil, error: :not_found) if item.nil?

        item.bought = @bought.nil? ? !item.bought : @bought
        ok = ActiveRecord::Base.transaction { (item.save && SyncPantry.call(user: @user, item:)) || raise(ActiveRecord::Rollback) }
        ok ? AddItem::Result.new(item:, error: nil) : AddItem::Result.new(item: item.reload, error: :pantry_failed)
      end
    end
  end
end
