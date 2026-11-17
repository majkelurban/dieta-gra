module Supplements
  # Marks every active supplement of one time of day as taken for a day (only the untaken ones are ticked);
  # if all of them were already taken, unticks them all. Errors: :user_required, :bad_time, :bad_date.
  class TakeGroup
    Outcome = Data.define(:error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, time_of_day:, date: :today)
      @user = user
      @time_of_day = time_of_day
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
    end

    def call
      today = FoodLog::Entries.today_for(@user) if @user
      return Outcome.new(error: :user_required) if @user.nil?
      return Outcome.new(error: :bad_time) unless Supplement::TIMES.include?(@time_of_day)
      return Outcome.new(error: :bad_date) unless @date.is_a?(Date) && @date <= today && @date >= today - Toggle::WINDOW

      supplements = @user.supplements.active.where(time_of_day: @time_of_day).to_a
      taken = SupplementLog.where(supplement_id: supplements.map(&:id), taken_on: @date).pluck(:supplement_id).to_set
      targets = taken.size == supplements.size ? supplements : supplements.reject { taken.include?(_1.id) }
      targets.each { Toggle.call(user: @user, supplement: _1, date: @date) }
      Outcome.new(error: nil)
    end
  end
end
