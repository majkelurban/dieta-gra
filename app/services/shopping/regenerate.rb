module Shopping
  # Rebuilds the planned items of an open list from the plan as it is now, keeping manual items and
  # items already ticked as bought (their plan-made twin is not duplicated: what was bought counts
  # against the need). Runs in one transaction under a lock on the list.
  # Result: Shopping::Generate::Result (list, skipped, error :user_required, :list_not_found, :closed).
  class Regenerate
    def self.call(...) = new(...).call

    def initialize(user:, list:)
      @user = user
      @list = list
    end

    def call
      return Generate::Result.new(list: nil, skipped: [], error: :user_required) if @user.nil?

      list = @user.shopping_lists.find_by(id: @list&.id)
      return Generate::Result.new(list: nil, skipped: [], error: :list_not_found) if list.nil?

      skipped = []
      ShoppingList.transaction do
        list.lock!
        return Generate::Result.new(list:, skipped: [], error: :closed) unless list.open?

        needs, skipped = Shopping::Needed.call(user: @user, from: list.from_date, to: list.to_date)
        bought = list.items.where(bought: true, stocked_quantity: 0).where.not(product_id: nil)
                     .reorder(nil).group(:product_id, :unit).sum("COALESCE(bought_quantity, quantity)")
        list.items.where(bought: false, manual: false).destroy_all
        lines = needs.filter_map { Shopping::Line.for(user: @user, need: _1, from: list.from_date, to: list.to_date) }
        lines = lines.filter_map { subtract_bought(_1, bought[[ _1.product.id, _1.unit ]]) }
        Shopping::Fill.call(list:, lines:, start_at: (list.items.maximum(:position) || -1) + 1)
      end
      Generate::Result.new(list:, skipped:, error: nil)
    end

    private

    def subtract_bought(line, bought_quantity)
      return line unless bought_quantity

      left = line.quantity - bought_quantity
      left.positive? ? line.with(quantity: left) : nil
    end
  end
end
