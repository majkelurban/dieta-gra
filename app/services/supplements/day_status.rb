module Supplements
  # Read-only: the user's active supplements for a day, with ticks, one row per supplement and slot, grouped by slot, plus the low-stock ones.
  class DayStatus
    Row = Data.define(:supplement, :slot, :units, :taken)
    Status = Data.define(:groups, :low, :rows) do
      def done = rows.count(&:taken)
    end

    def self.call(...) = new(...).call

    def initialize(user:, date: :today)
      @user = user
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
    end

    def call
      supplements = @user.supplements.active.order(:position, :name).to_a
      taken = SupplementLog.where(supplement_id: supplements.map(&:id), taken_on: @date).pluck(:supplement_id, :slot).to_set
      rows = Supplement::TIMES.flat_map do |slot|
        supplements.select { _1.units_for(slot).positive? }.map { Row.new(supplement: _1, slot:, units: _1.units_for(slot), taken: taken.include?([ _1.id, slot ])) }
      end
      groups = rows.group_by(&:slot)
      Status.new(groups:, low: supplements.select(&:low?).sort_by { _1.days_left }, rows:)
    end
  end
end
