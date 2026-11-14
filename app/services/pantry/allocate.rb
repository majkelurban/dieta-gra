module Pantry
  # Reserves pantry stock for the not yet eaten plan entries of `user` between `from` and `to`
  # (inclusive, at most 366 days; Date or ISO 8601 string). It RECALCULATES the range: the
  # reservations of those entries are dropped and made again, chronologically (day, slot in the order
  # of the day, position), so the earliest meals get the stock first. Stock reserved by entries
  # outside the range stays reserved. Eaten entries are not touched.
  #
  # What a meal needs: the recipe's stored grams, or, when the entry has a target kcal, the grams
  # from Recipes::Scale. For rows counted in pieces the need is rounded UP to whole pieces.
  # A row is skipped for a meal when it expires before the meal's day; that is reported, not hidden.
  #
  # Result: `allocated` (number of reservations made), `shortages` (what could not be covered:
  # entry, product, missing amount, its unit and a reason: :short, :not_in_pantry, :expired,
  # :piece_weight_missing), `skipped` (entries that could not be calculated: entry and reason, e.g.
  # :no_ingredients or an error from Recipes::Scale) and `error`
  # (:user_required, :invalid_date, :invalid_range, :conflict) with `success?`.
  #
  # Over-reservation: if a pantry row is lowered (SetQuantity) below what is reserved, nothing is
  # trimmed automatically; the next Allocate over the affected dates recalculates it, and the
  # earliest meals keep the stock. A meal can get only some of its ingredients (earliest-first;
  # `shortages` lists the rest). Pieces are rounded up per meal. The pantry has no variants yet,
  # so only a product's own pantry row is used.
  class Allocate
    Shortage = Data.define(:entry, :product, :missing, :unit, :reason)
    Skipped = Data.define(:entry, :reason)
    Result = Data.define(:allocated, :shortages, :skipped, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, from:, to:)
      @user = user
      @from = from
      @to = to
    end

    def call
      return failure(:user_required) if @user.nil?

      from = FoodLog::Entries.parse_date(@from)
      to = FoodLog::Entries.parse_date(@to)
      return failure(:invalid_date) if from.nil? || to.nil?
      return failure(:invalid_range) if to < from || (to - from) >= MealPlans::Adjust::MAX_DAYS

      ActiveRecord::Base.transaction(requires_new: true) { run(from, to) }
    rescue ActiveRecord::InvalidForeignKey, ActiveRecord::RecordNotUnique
      # An entry or pantry row changed under us despite the locks: nothing was saved.
      failure(:conflict)
    end

    private

    def run(from, to)
      items = Support.lock_items(@user).includes(:product).to_a.group_by(&:product_id).transform_values { |b| b.sort_by { [ _1.expires_on ? 0 : 1, _1.expires_on || Date.current, _1.id ] } }
      # Entries are locked after the pantry rows, so marking eaten, replacing or removing a meal
      # cannot slip in between the read and the insert.
      locked_ids = MealPlanEntry.uneaten.where(user_id: @user.id, planned_on: from..to).order(:id).lock.pluck(:id)
      entries = MealPlanEntry.where(id: locked_ids).ordered.includes(:exclusions, recipe: { ingredients: :product }).to_a
      PantryAllocation.where(meal_plan_entry_id: entries.map(&:id)).delete_all

      held = PantryAllocation.where(pantry_item_id: items.values.flatten.map(&:id)).joins(:meal_plan_entry)
                             .merge(MealPlanEntry.uneaten).group(:pantry_item_id).sum(:quantity)
      @free = items.values.flatten.to_h { |item| [ item.id, [ item.quantity - held.fetch(item.id, 0), 0 ].max ] }
      @rows = []
      @shortages = []
      @skipped = []

      entries.each { |entry| allocate_entry(entry, items) }
      PantryAllocation.insert_all!(@rows) if @rows.any?
      Result.new(allocated: @rows.size, shortages: @shortages, skipped: @skipped, error: nil)
    end

    def allocate_entry(entry, items)
      needs, error = Needs.for_entry(entry)
      return @skipped << Skipped.new(entry:, reason: error) if error

      needs.each do |product, grams|
        batches = items[product.id]
        next @shortages << Shortage.new(entry:, product:, missing: grams.ceil(2), unit: "g", reason: :not_in_pantry) if batches.nil?

        amount = Needs.in_unit(batches.first, grams)
        next @shortages << Shortage.new(entry:, product:, missing: grams.ceil(2), unit: "g", reason: :piece_weight_missing) if amount.nil?

        # Batches are sorted soonest-expiry first; one that expires before the meal's day cannot be used.
        usable = batches.reject { _1.expires_on && _1.expires_on < entry.planned_on }
        next @shortages << Shortage.new(entry:, product:, missing: amount, unit: batches.first.unit, reason: :expired) if usable.empty?

        remaining = amount
        usable.each do |item|
          take = [ remaining, @free[item.id] ].min
          next unless take.positive?

          reserve(entry, item, take)
          remaining -= take
          break if remaining <= 0
        end
        @shortages << Shortage.new(entry:, product:, missing: remaining, unit: batches.first.unit, reason: :short) if remaining.positive?
      end
    end

    def reserve(entry, item, quantity)
      @free[item.id] -= quantity
      @rows << { pantry_item_id: item.id, meal_plan_entry_id: entry.id, quantity: }
    end

    def failure(error)
      Result.new(allocated: 0, shortages: [], skipped: [], error:)
    end
  end
end
