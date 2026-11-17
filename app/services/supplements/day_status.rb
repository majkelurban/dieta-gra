module Supplements
  # Read-only: the user's active supplements for a day, with ticks, grouped by time of day, plus the low-stock ones.
  class DayStatus
    Row = Data.define(:supplement, :taken)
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
      taken = SupplementLog.where(supplement_id: supplements.map(&:id), taken_on: @date).pluck(:supplement_id).to_set
      rows = supplements.map { Row.new(supplement: _1, taken: taken.include?(_1.id)) }
      groups = Supplement::TIMES.index_with { |t| rows.select { _1.supplement.time_of_day == t } }.reject { |_, r| r.empty? }
      Status.new(groups:, low: supplements.select(&:low?).sort_by { _1.days_left }, rows:)
    end
  end
end
