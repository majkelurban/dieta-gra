module Pantry
  # Takes from the pantry what a just eaten plan entry used (called by MealPlans::MarkEaten). It
  # runs in its own transaction and locks the user's pantry rows itself (inside MarkEaten that is a
  # savepoint and a second, deliberate fresh read under the lock). Eating does not need the pantry to
  # cover the meal: it takes as much as there is and never goes below zero. Eating can reduce stock
  # that was reserved for later meals; those reservations are not trimmed, the next Allocate over
  # the dates recalculates them (same policy as after SetQuantity). What was missing is reported in `shortfalls`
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

      ActiveRecord::Base.transaction(requires_new: true) do
        items = Support.lock_items(@user).includes(:product).where(product_id: needs.map { |product, _| product.id }).to_a.group_by(&:product_id)
        changed = []
        shortfalls = []
        needs.each do |product, grams|
          batches = items[product.id]&.sort_by { [ _1.expires_on ? 0 : 1, _1.expires_on || Date.current, _1.id ] } or next
          amount = Needs.in_unit(batches.first, grams) or next
          remaining = amount
          batches.each do |item|
            take = [ remaining, item.quantity ].min
            next unless take.positive?

            # update_columns is safe: take <= quantity, so the DB check (>= 0) cannot be violated.
            item.update_columns(quantity: item.quantity - take, updated_at: Time.current)
            changed << item
            remaining -= take
            break if remaining <= 0
          end
          shortfalls << Shortfall.new(product:, missing: remaining, unit: batches.first.unit) if remaining.positive?
        end
        Result.new(items: changed, shortfalls:, error: nil)
      end
    end
  end
end
