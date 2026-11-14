module Shopping
  # Closes an open list of the user: every ticked item that has a product and an amount goes to the
  # pantry (Pantry::AddItem, amount in the item's unit), then the list becomes "done". One transaction:
  # if any pantry add fails nothing is stored and the list stays open. Manual items and items with
  # no amount are not stocked (counted in `skipped`).
  # Result: `list`, `added` (count), `skipped` (count), `error` (:user_required, :list_not_found,
  # :closed, :pantry_failed) and `success?`.
  class Finish
    Result = Data.define(:list, :added, :skipped, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, list:)
      @user = user
      @list = list
    end

    def call
      return fail_with(nil, :user_required) if @user.nil?

      list = @user.shopping_lists.find_by(id: @list&.id)
      return fail_with(nil, :list_not_found) if list.nil?

      added = skipped = 0
      error = nil
      ShoppingList.transaction do
        list.lock!
        if !list.open?
          error = :closed
          raise ActiveRecord::Rollback
        end

        list.items.where(bought: true).includes(:product).each do |item|
          next skipped += 1 if item.product.nil? || item.purchased_quantity.nil?

          result = Pantry::AddItem.call(user: @user, product: item.product,
                                        expires_on: item.expires_on, **(item.unit == "piece" ? { pieces: item.purchased_quantity } : { grams: item.purchased_quantity }))
          if result.success?
            added += 1
          else
            error = :pantry_failed
            raise ActiveRecord::Rollback
          end
        end
        list.update!(status: "done")
      end
      error ? fail_with(list, error) : Result.new(list:, added:, skipped:, error: nil)
    end

    private

    def fail_with(list, error) = Result.new(list:, added: 0, skipped: 0, error:)
  end
end
