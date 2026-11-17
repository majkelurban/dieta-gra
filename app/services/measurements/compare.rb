module Measurements
  # Change per field between the first and the last measurement inside from..to (inclusive); fields with fewer than
  # two points are left out. Returns { field => { from: Decimal, to: Decimal, delta: Decimal } }.
  # With from: nil it starts at the user's very first measurement ("since the start").
  class Compare
    def self.call(...) = new(...).call

    def initialize(user:, from: nil, to: nil)
      @user = user
      @from = from
      @to = to || (user && FoodLog::Entries.today_for(user))
    end

    def call
      return {} if @user.nil?

      scope = @user.body_measurements.where(measured_on: ..@to)
      scope = scope.where(measured_on: @from..) if @from
      rows = scope.order(:measured_on).to_a
      BodyMeasurement::FIELDS.each_with_object({}) do |field, out|
        vals = rows.filter_map { _1[field] }
        next if vals.size < 2

        out[field] = { from: vals.first, to: vals.last, delta: (vals.last - vals.first).round(1) }
      end
    end
  end
end
