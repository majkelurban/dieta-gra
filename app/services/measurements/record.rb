module Measurements
  # Upserts one day's measurements. Takes any subset of BodyMeasurement::FIELDS; blank values are "not given"
  # (they never wipe an existing value). Accepts "81,5". The date may not be in the future.
  # Result: measurement, error (:user_required, :bad_date, :nothing_given, :invalid), success?.
  class Record
    Result = Data.define(:measurement, :error) do
      def success? = error.nil?
    end

    NUMBER = /\A\d{1,3}(\.\d{1,2})?\z/

    def self.call(...) = new(...).call

    def initialize(user:, date: :today, **fields)
      @user = user
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
      @fields = fields
    end

    def call
      return Result.new(measurement: nil, error: :user_required) if @user.nil?
      return Result.new(measurement: nil, error: :bad_date) unless @date.is_a?(Date) && @date <= FoodLog::Entries.today_for(@user)

      values = {}
      @fields.each do |key, raw|
        field = key.to_sym
        next unless BodyMeasurement::FIELDS.include?(field)

        text = raw.to_s.strip.tr(",", ".")
        next if text.empty?
        return Result.new(measurement: nil, error: :invalid) unless text.match?(NUMBER)

        values[field] = BigDecimal(text).round(1)
      end
      return Result.new(measurement: nil, error: :nothing_given) if values.empty?

      record = @user.body_measurements.find_or_initialize_by(measured_on: @date)
      record.assign_attributes(values)
      return Result.new(measurement: record, error: :invalid) unless record.save

      Game::Hooks.measurement(@user, record)
      Result.new(measurement: record, error: nil)
    rescue ActiveRecord::RecordNotUnique
      attempts = (attempts || 0) + 1
      retry if attempts < 2
      raise
    end
  end
end
