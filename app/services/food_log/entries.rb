module FoodLog
  # Shared helpers for the logging services (date rules, saving, failures).
  module Entries
    module_function

    def failure(entry, attribute, error, **options)
      entry.errors.add(attribute, error, **options)
      Result.new(entry:, success: false)
    end

    # A grams amount as BigDecimal (2 places) when it is an Integer, Float or BigDecimal in
    # (0, 100000]; nil otherwise. Shared by LogProduct and MealPlans::AddProductEntry.
    def parse_grams(value)
      return nil unless value.is_a?(Integer) || value.is_a?(Float) || value.is_a?(BigDecimal)
      return nil unless value.finite?

      g = value.to_d.round(2)
      g.positive? && g <= 100_000 ? g : nil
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

      [ date, nil ]
    end

    def date_failure(entry, date, key)
      entry.eaten_on = date
      failure(entry, :eaten_on, key)
    end

    def save(entry)
      saved = ActiveRecord::Base.transaction(requires_new: true) do
        entry.save.tap do |ok|
          next unless ok

          Challenges::Refresh.call(user: entry.user)
          Game::Hooks.meal_logged(entry)
        end
      end
      Result.new(entry:, success: saved)
    rescue ActiveRecord::InvalidForeignKey
      failure(entry, :base, :no_longer_exists)
    end
  end
end
