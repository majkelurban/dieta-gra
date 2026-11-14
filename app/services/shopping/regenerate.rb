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
        list.items.where(bought: false, manual: false).destroy_all
        lines = needs.filter_map { Shopping::Line.for(user: @user, need: _1, from: list.from_date, to: list.to_date) }
        Shopping::Fill.call(list:, lines:, start_at: (list.items.maximum(:position) || -1) + 1)
      end
      Generate::Result.new(list:, skipped:, error: nil)
    end
  end
end
