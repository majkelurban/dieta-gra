module FoodLog
  # Shared helpers for the logging services (date rules, saving, failures).
  module Entries
    MAX_DAYS_BACK = 30

    module_function

    def fail(entry, attribute, error)
      entry.errors.add(attribute, error)
      LogRecipe::Result.new(entry:, success: false)
    end

    def save(entry, user, eaten_on)
      today = Time.use_zone(user.time_zone) { Time.zone.today }
      date = eaten_on.nil? ? today : eaten_on
      entry.eaten_on = date
      return fail(entry, :eaten_on, :in_future) if entry.eaten_on && entry.eaten_on > today
      return fail(entry, :eaten_on, :too_old) if entry.eaten_on && entry.eaten_on < today - MAX_DAYS_BACK

      saved = ActiveRecord::Base.transaction(requires_new: true) { entry.save }
      LogRecipe::Result.new(entry:, success: saved)
    rescue ActiveRecord::InvalidForeignKey
      fail(entry, :base, :not_visible)
    end
  end
end
