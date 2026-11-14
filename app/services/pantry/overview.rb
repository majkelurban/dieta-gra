module Pantry
  # Read-only list of the user's pantry for its screen: every row with its product, expiry status
  # and what the plan has reserved. Items are ordered by expiry date (soonest first, no date last),
  # then product name. Reservations count only entries not eaten yet; they are loaded in one query.
  #
  # `status`: :expired (date before today), :soon (today up to SOON_DAYS days ahead), :ok (later
  # date) or :none (no date). A row with no stock keeps its status of :none/:ok/..., it is just empty.
  #
  # Result: `rows` (Row: item, status, reserved, free, reservations), `error` (:user_required) and
  # `success?`. `reservations` are PantryAllocation records with the meal plan entry preloaded.
  class Overview
    SOON_DAYS = 3

    Row = Data.define(:item, :status, :reserved, :free, :reservations) do
      def over_reserved? = reserved > item.quantity
    end
    Result = Data.define(:rows, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:)
      @user = user
    end

    def call
      return Result.new(rows: [], error: :user_required) if @user.nil?

      today = FoodLog::Entries.today_for(@user)
      items = PantryItem.where(user_id: @user.id).includes(:product).to_a
      reservations = PantryAllocation.where(pantry_item_id: items.map(&:id))
                                     .joins(:meal_plan_entry).merge(MealPlanEntry.uneaten)
                                     .includes(meal_plan_entry: %i[recipe product]).group_by(&:pantry_item_id)
      rows = items.map { build(_1, reservations.fetch(_1.id, []), today) }
      Result.new(rows: rows.sort_by { |r| [ r.item.expires_on ? 0 : 1, r.item.expires_on || today, r.item.product.name.downcase, r.item.id ] }, error: nil)
    end

    private

    def build(item, reservations, today)
      reserved = reservations.sum(BigDecimal("0")) { _1.quantity }
      reservations = reservations.sort_by { _1.meal_plan_entry.planned_on }
      Row.new(item:, status: status(item.expires_on, today), reserved:, free: [ item.quantity - reserved, 0 ].max, reservations:)
    end

    def status(date, today)
      return :none if date.nil?
      return :expired if date < today

      date <= today + SOON_DAYS ? :soon : :ok
    end
  end
end
