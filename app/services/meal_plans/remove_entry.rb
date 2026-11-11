module MealPlans
  # Removes a not yet eaten plan entry owned by `user`. Eaten entries stay (they link to history).
  class RemoveEntry
    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      found = Support.find_entry(@user, @entry)
      return Support.failure(MealPlanEntry.new, :base, :not_found) if found.nil?

      found.with_lock do
        return Support.failure(found, :base, :already_eaten) if found.eaten?

        found.destroy
        Result.new(entry: found, success: found.destroyed?)
      end
    end
  end
end
