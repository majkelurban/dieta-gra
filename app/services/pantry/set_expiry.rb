module Pantry
  # Sets (or clears, with a blank date) the expiry of one batch. If the user already has a batch of the same
  # product with that date, the two are merged (amounts add up, reservations move over). Result responds to
  # `success?` and `item`.
  class SetExpiry
    Result = Data.define(:item, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, item:, expires_on:)
      @user = user
      @item = item
      @expires_on = expires_on
    end

    def call
      date = @expires_on.to_s.strip.empty? ? nil : (Date.iso8601(@expires_on.to_s) rescue :bad)
      return Result.new(item: @item, success: false) if date == :bad

      PantryItem.transaction do
        item = PantryItem.lock.find_by(id: @item.id, user_id: @user.id)
        return Result.new(item: @item, success: false) if item.nil?

        twin = PantryItem.lock.where(user_id: @user.id, product_id: item.product_id, expires_on: date).where.not(id: item.id).first
        if twin
          twin.update!(quantity: twin.quantity + item.quantity)
          PantryAllocation.where(pantry_item_id: item.id).update_all(pantry_item_id: twin.id)
          item.destroy!
          Result.new(item: twin, success: true)
        else
          Result.new(item:, success: item.update(expires_on: date))
        end
      end
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      Result.new(item: @item, success: false)
    end
  end
end
