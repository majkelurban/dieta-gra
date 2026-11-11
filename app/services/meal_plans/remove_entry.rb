module MealPlans
  # Removes a not yet eaten plan entry owned by `user`. Eaten entries stay (they link to history).
  # Its pantry reservations go with it (database cascade).
  class RemoveEntry
    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      Support.with_locked_entry(@user, @entry) do |found|
        next Support.failure(found, :base, :already_eaten) if found.eaten?

        found.destroy
        Result.new(entry: found, success: found.destroyed?)
      end
    end
  end
end
