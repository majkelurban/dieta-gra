module FoodLog
  # Deletes one food log entry of `user` that has no plan entry (a product or a recipe logged on
  # its own). An entry that belongs to a plan entry is refused (:linked_to_plan): that one is
  # undone with MealPlans::UnmarkEaten, which also keeps the plan in order. The entry is locked, so
  # a double click cannot fail halfway. Failures: unknown entry (:not_found), :linked_to_plan.
  class RemoveEntry
    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      return Entries.failure(FoodLogEntry.new, :base, :not_found) if @user.nil? || @entry.nil?

      ActiveRecord::Base.transaction(requires_new: true) do
        found = FoodLogEntry.lock.find_by(id: @entry.id, user_id: @user.id)
        next Entries.failure(FoodLogEntry.new, :base, :not_found) if found.nil?
        next Entries.failure(found, :base, :linked_to_plan) if MealPlanEntry.exists?(food_log_entry_id: found.id)

        found.destroy!
        Game::Hooks.food_removed(found)
        Challenges::Refresh.call(user: @user)
        Result.new(entry: found, success: true)
      end
    end
  end
end
