module Activities
  # Adds a timed sport entry. Minutes accept "45" or "45 min"; junk, zero and more than 24 h fail.
  class Record
    Result = Data.define(:log, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, sport:, minutes:, date: :today)
      @user = user
      @sport = sport.to_s
      @minutes = minutes.to_s.strip
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
    end

    def call
      return Result.new(log: nil, error: :user_required) if @user.nil?
      return Result.new(log: nil, error: :invalid_date) unless @date.is_a?(Date)
      return Result.new(log: nil, error: :sport) unless Energy::Sports::MET.key?(@sport)
      return Result.new(log: nil, error: :minutes) unless @minutes.match?(/\A\d{1,4}(\s*min)?\z/i)

      log = @user.activity_logs.new(performed_on: @date, sport: @sport, minutes: @minutes.to_i)
      log.save ? Result.new(log:, error: nil) : Result.new(log:, error: :minutes)
    end
  end
end
