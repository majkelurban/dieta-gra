module Shopping
  # Adds a manual item ("Dopisz") to the user's open list. `name` is required; `quantity` is optional
  # (nil = "some"), a number above zero. Returns Shopping::AddItem::Result with `item` and `error`
  # (:user_required, :list_not_found, :closed, :invalid).
  class AddItem
    Result = Data.define(:item, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, list:, name:, quantity: nil, unit: "g")
      @user = user
      @list = list
      @name = name
      @quantity = quantity
      @unit = unit
    end

    def call
      return Result.new(item: nil, error: :user_required) if @user.nil?

      list = @user.shopping_lists.find_by(id: @list&.id)
      return Result.new(item: nil, error: :list_not_found) if list.nil?
      return Result.new(item: nil, error: :closed) unless list.open?

      list.with_lock do
        return Result.new(item: nil, error: :closed) unless list.open?

        item = list.items.build(name: @name.to_s, quantity: @quantity, unit: @unit.to_s, manual: true,
                                position: (list.items.maximum(:position) || -1) + 1)
        item.save ? Result.new(item:, error: nil) : Result.new(item:, error: :invalid)
      end
    end
  end
end
