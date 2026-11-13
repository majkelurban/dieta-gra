module MealPlans
  # Shared helpers for the plan services.
  module Support
    module_function

    FIRST_DAY = Date.new(2000, 1, 1)
    FUTURE_DAYS = 366

    # The days the plan can show and plan: from 2000-01-01 up to a year ahead of the user's today.
    def plannable?(date, today) = date.between?(FIRST_DAY, today + FUTURE_DAYS)

    def failure(entry, attribute, error)
      entry.errors.add(attribute, error)
      Result.new(entry:, success: false)
    end

    # Per-user advisory lock shared by the services that plan many entries at once (Generate,
    # AddEntries), so two such calls never interleave. Released at the end of the transaction.
    def lock_user(user)
      sql = MealPlanEntry.sanitize_sql([ "SELECT pg_advisory_xact_lock(hashtextextended(?, 0))", "meal_plan_generate:#{user.id}" ])
      MealPlanEntry.connection.select_value(sql)
    end

    # Serialises adds to one slot (day + meal type), so two quick clicks never get the same position.
    def lock_slot(user, date, meal_type)
      key = "meal_plan:#{user.id}:#{date}:#{meal_type}"
      sql = MealPlanEntry.sanitize_sql([ "SELECT pg_advisory_xact_lock(hashtextextended(?, 0))", key ])
      MealPlanEntry.connection.select_value(sql)
    end

    def valid_target?(target)
      (target.is_a?(Integer) || target.is_a?(Float) || target.is_a?(BigDecimal)) && target.finite? && target >= 1 && target <= 100_000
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
