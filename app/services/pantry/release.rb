module Pantry
  # Drops reservations of NOT yet eaten plan entries of `user`: either one `entry:`, or all entries
  # between `from:` and `to:` (inclusive, at most 366 days). Eaten entries, other users' entries and
  # unknown ids are left alone (count 0, still a success). The stock itself is not changed.
  #
  # Result: `count` of removed reservations, `error` (:user_required, :invalid_arguments,
  # :invalid_date, :invalid_range) and `success?`.
  class Release
    Result = Data.define(:count, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, entry: nil, from: nil, to: nil)
      @user = user
      @entry = entry
      @from = from
      @to = to
    end

    def call
      return failure(:user_required) if @user.nil?

      scope = MealPlanEntry.uneaten.where(user_id: @user.id)
      if @entry && @from.nil? && @to.nil?
        scope = scope.where(id: @entry.id)
      elsif @entry.nil? && @from && @to
        from = FoodLog::Entries.parse_date(@from)
        to = FoodLog::Entries.parse_date(@to)
        return failure(:invalid_date) if from.nil? || to.nil?
        return failure(:invalid_range) if to < from || (to - from) >= MealPlans::Adjust::MAX_DAYS

        scope = scope.where(planned_on: from..to)
      else
        return failure(:invalid_arguments)
      end

      ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_items(@user).pluck(:id)
        Result.new(count: PantryAllocation.where(meal_plan_entry_id: scope.select(:id)).delete_all, error: nil)
      end
    end

    private

    def failure(error) = Result.new(count: 0, error:)
  end
end
