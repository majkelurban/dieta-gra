module Steps
  # Sets the step count of a day (replaces, does not add). Accepts "8 500" or "8500"; the day may not be in the future.
  # Result: log, error (:user_required, :bad_date, :invalid), success?.
  class Record
    Result = Data.define(:log, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, steps:, date: :today, source: "manual")
      @user = user
      @steps = steps
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
      @source = source
    end

    def call
      return Result.new(log: nil, error: :user_required) if @user.nil?
      return Result.new(log: nil, error: :bad_date) unless @date.is_a?(Date) && @date <= FoodLog::Entries.today_for(@user)

      text = @steps.to_s.gsub(/[\s\u00a0]/, "")
      return Result.new(log: nil, error: :invalid) unless text.match?(/\A\d{1,6}\z/)

      log = @user.step_logs.find_or_initialize_by(logged_on: @date)
      log.assign_attributes(steps: text.to_i, source: @source)
      return Result.new(log:, error: :invalid) unless log.save

      Game::Hooks.steps(@user, log)
      Result.new(log:, error: nil)
    rescue ActiveRecord::RecordNotUnique
      attempts = (attempts || 0) + 1
      retry if attempts < 2
      raise
    end
  end
end
