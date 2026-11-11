module Pantry
  # Takes from the pantry what a just eaten plan entry used (called by MealPlans::MarkEaten inside
  # its transaction, after the pantry rows were locked). Eating never depends on the pantry: it takes
  # as much as there is and never goes below zero. What was missing is reported in `shortfalls`
  # (product, missing amount, unit) so the user can be told to update the stock.
  #
  # Products that are not in the pantry are not a shortfall (the user may simply not track them).
  # Products with no usable amount (pieces without a piece weight) are skipped. Needs that cannot be
  # calculated (no ingredients, bad target) take nothing.
  #
  # Result: `items` (changed pantry rows), `shortfalls` and `error` (:user_required).
  class Consume
    Shortfall = Data.define(:product, :missing, :unit)
    Result = Data.define(:items, :shortfalls, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      return Result.new(items: [], shortfalls: [], error: :user_required) if @user.nil? || @entry.nil?

      needs, error = Needs.for_entry(@entry)
      return Result.new(items: [], shortfalls: [], error: nil) if error

      items = Support.lock_items(@user).includes(:product).where(product_id: needs.map { _1[0].id }).index_by(&:product_id)
      changed = []
      shortfalls = []
      needs.each do |product, grams|
        item = items[product.id] or next
        amount = Needs.in_unit(item, grams) or next
        take = [ amount, item.quantity ].min
        if take.positive?
          item.update_columns(quantity: item.quantity - take, updated_at: Time.current)
          changed << item
        end
        shortfalls << Shortfall.new(product:, missing: amount - take, unit: item.unit) if take < amount
      end
      Result.new(items: changed, shortfalls:, error: nil)
    end
  end
end
