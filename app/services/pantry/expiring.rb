module Pantry
  # What the user should be told about: pantry rows with stock that are already past their date
  # (`expired`) or expire today or within `within_days` days (`expiring_soon`, default 3, 0..365).
  # Rows without a date or with zero stock are left out. Both lists are ordered by date.
  #
  # Result: `expired`, `expiring_soon`, `error` (:user_required, :invalid_days) and `success?`.
  class Expiring
    DEFAULT_DAYS = 3
    MAX_DAYS = 365

    Report = Data.define(:expired, :expiring_soon, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, within_days: DEFAULT_DAYS)
      @user = user
      @within_days = within_days
    end

    def call
      return failure(:user_required) if @user.nil?
      return failure(:invalid_days) unless @within_days.is_a?(Integer) && @within_days.between?(0, MAX_DAYS)

      today = FoodLog::Entries.today_for(@user)
      scope = PantryItem.where(user_id: @user.id).where.not(quantity: 0).where.not(expires_on: nil)
                        .includes(:product).order(:expires_on, :id)
      Report.new(expired: scope.where(expires_on: ...today).to_a,
                 expiring_soon: scope.where(expires_on: today..(today + @within_days)).to_a, error: nil)
    end

    private

    def failure(error) = Report.new(expired: [], expiring_soon: [], error:)
  end
end
