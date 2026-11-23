module MealPlans
  # Undoes MarkEaten: the plan entry becomes planned again and its food log entry is deleted, so
  # the day's totals drop back. The entry is locked (as in MarkEaten), so a double click cannot
  # undo twice. Pantry stock is NOT given back: Pantry::Consume does not record what it took, so the
  # amounts are unknown; the caller tells the user to correct the stock by hand. Reservations
  # for today and later days are made again (Pantry::Allocate for that day).
  #
  # Returns a MealPlans::Result with `entry`. Failures: unknown entry (:not_found) and an entry
  # that is not eaten (:not_eaten).
  class UnmarkEaten
    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      return Support.failure(MealPlanEntry.new, :base, :not_found) if @user.nil? || @entry.nil?

      ActiveRecord::Base.transaction(requires_new: true) do
        Pantry::Support.lock_items(@user).pluck(:id)
        unmark
      end
    end

    private

    def unmark
      Support.with_locked_entry(@user, @entry) do |found|
        next Support.failure(found, :base, :not_eaten) unless found.eaten?

        log = found.food_log_entry
        found.update!(food_log_entry: nil)
        log.destroy!
        Game::Hooks.food_removed(log)
        Challenges::Refresh.call(user: @user)
        Pantry::Allocate.call(user: @user, from: found.planned_on, to: found.planned_on) if found.planned_on >= FoodLog::Entries.today_for(@user)
        Result.new(entry: found, success: true)
      end
    end
  end
end
