module FoodLog
  # Shared helpers for the logging services (date rules, saving, failures).
  module Entries
    MAX_DAYS_BACK = 30

    module_function

    def failure(entry, attribute, error, **options)
      entry.errors.add(attribute, error, **options)
      Result.new(entry:, success: false)
    end

    def today_for(user) = Time.use_zone(user.time_zone) { Time.zone.today }

    # A Date or an ISO 8601 date string; anything else (nil, Time, DateTime, garbage) gives nil.
    def parse_date(value)
      case value
      when DateTime then nil
      when Date then value
      when String then Date.iso8601(value)
      end
    rescue Date::Error
      nil
    end

    # nil means "today in the user's time zone". Accepts a Date or an ISO 8601 date string.
    # Returns [date, error_key]; error_key is nil when the date is acceptable.
    def resolve_date(user, value)
      today = today_for(user)
      date = value.nil? ? today : parse_date(value)
      return [ nil, :invalid ] if date.nil?
      return [ date, :in_future ] if date > today
      return [ date, :too_old ] if date < today - MAX_DAYS_BACK

      [ date, nil ]
    end

    def date_failure(entry, date, key)
      entry.eaten_on = date
      options = key == :too_old ? { count: MAX_DAYS_BACK } : {}
      failure(entry, :eaten_on, key, **options)
    end

    def save(entry)
      saved = ActiveRecord::Base.transaction(requires_new: true) { entry.save }
      Result.new(entry:, success: saved)
    rescue ActiveRecord::InvalidForeignKey
      failure(entry, :base, :no_longer_exists)
    end
  end
end
