module MealPlans
  # Shared helpers for the plan services.
  module Support
    MAX_DAYS_BACK = FoodLog::Entries::MAX_DAYS_BACK

    module_function

    def failure(entry, attribute, error, **options)
      entry.errors.add(attribute, error, **options)
      Result.new(entry:, success: false)
    end

    # Plan entries may be placed up to 30 days back and any time ahead.
    def date_error(user, date)
      return :invalid if date.nil?

      :too_old if date < FoodLog::Entries.today_for(user) - MAX_DAYS_BACK
    end

    # Runs the block in a savepoint with the user's plan entry locked (re-read by id AND owner inside
    # the lock, so a row deleted by a parallel request gives :not_found instead of an exception).
    # The block returns a Result; raise ActiveRecord::Rollback inside to undo everything.
    def with_locked_entry(user, entry)
      return failure(MealPlanEntry.new, :base, :not_found) if user.nil? || entry.nil?

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        found = MealPlanEntry.lock.find_by(id: entry.id, user_id: user.id)
        result = found ? yield(found) : failure(MealPlanEntry.new, :base, :not_found)
        raise ActiveRecord::Rollback unless result.success?
      end
      result
    end
  end
end
