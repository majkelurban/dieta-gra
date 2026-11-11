module Pantry
  # Removes a pantry row owned by `user`.
  class RemoveItem
    def self.call(...) = new(...).call

    def initialize(user:, item:)
      @user = user
      @item = item
    end

    def call
      Support.with_locked_item(@user, @item) do |found|
        found.destroy
        Result.new(item: found, success: found.destroyed?)
      end
    end
  end
end
