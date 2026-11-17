module Measurements
  # Points [[date, value], ...] of one field over the last `days` days, oldest first. Weight is smoothed with a
  # 7-day moving average (mean of the measurements in the 7 days up to that point); circumferences are raw points,
  # since they are measured rarely. Unknown field gives [].
  class Trend
    WINDOW = 7

    def self.call(...) = new(...).call

    def initialize(user:, field:, days: 30, today: nil)
      @user = user
      @field = field.to_s.to_sym
      @days = days.to_i.clamp(1, 3650)
      @today = today || (user && FoodLog::Entries.today_for(user))
    end

    def call
      return [] if @user.nil? || BodyMeasurement::FIELDS.exclude?(@field)

      rows = @user.body_measurements.where.not(@field => nil).where(measured_on: (@today - @days - WINDOW)..@today)
                  .order(:measured_on).pluck(:measured_on, @field)
      from = @today - @days
      return rows.select { |d, _| d >= from } unless @field == :weight_kg

      rows.select { |d, _| d >= from }.map do |d, _|
        window = rows.select { |d2, _| d2 > d - WINDOW && d2 <= d }.map(&:last)
        [ d, (window.sum / window.size).round(1) ]
      end
    end
  end
end
