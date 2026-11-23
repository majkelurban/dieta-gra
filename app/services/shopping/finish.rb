module Shopping
  # "Zakończ zakupy": takes the bought amounts and expiry dates entered on the finish screen and syncs the pantry with
  # the list (ticked items go in, unticked ones are taken back; only the difference is ever added, so it can be
  # repeated to correct a mistake). The list stays open. `entries` is { item_id => { quantity: BigDecimal|nil, expires_on: Date|nil } }.
  # Result responds to `success?`, has `error` (:user_required, :list_not_found, :pantry_failed).
  class Finish
    Result = Data.define(:list, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, list:, entries: {})
      @user = user
      @list = list
      @entries = entries
    end

    def call
      return Result.new(list: nil, error: :user_required) if @user.nil?

      list = @user.shopping_lists.find_by(id: @list&.id)
      return Result.new(list: nil, error: :list_not_found) if list.nil?

      ok = ShoppingList.transaction do
        list.lock!
        list.items.includes(:product).where.not(product_id: nil).all? do |item|
          entry = @entries[item.id.to_s]
          if item.bought && entry
            item.bought_quantity = entry[:quantity]
            item.expires_on = entry[:expires_on]
          end
          (item.bought_quantity_changed? || item.expires_on_changed? ? item.save : true) && SyncPantry.call(user: @user, item:)
        end || raise(ActiveRecord::Rollback)
      end
      Game::Hooks.list_finished(@user, list) if ok && list.items.where(bought: true).exists?
      Result.new(list:, error: ok ? nil : :pantry_failed)
    end
  end
end
