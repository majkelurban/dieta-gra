module MealPlans
  # Shared helpers for the plan services.
  module Support
    MAX_DAYS_BACK = 30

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

    def find_entry(user, entry)
      return nil if user.nil? || entry.nil?

      MealPlanEntry.find_by(id: entry.id, user_id: user.id)
    end
  end
end
