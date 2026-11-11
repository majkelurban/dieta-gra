module MealPlans
  # Marks a plan entry as eaten: logs ONE portion through FoodLog::LogRecipe on the day the meal
  # was planned for (so a forgotten meal marked the next day lands on its own day), using the
  # entry's meal type and target kcal, and links the log entry back. The plan entry row is
  # locked, so double clicks and races cannot log the meal twice; if the link cannot be saved,
  # the log entry is rolled back too.
  #
  # Returns a MealPlans::Result with `entry` and `food_log_entry`. Failures: unknown entry, already
  # eaten, and anything LogRecipe refuses (future day, more than 30 days back, invisible recipe,
  # uncalculable recipe): its messages are copied to `entry.errors[:base]`.
  class MarkEaten
    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      Support.with_locked_entry(@user, @entry) do |found|
        next Support.failure(found, :base, :already_eaten) if found.eaten?

        log = FoodLog::LogRecipe.call(user: @user, recipe: found.recipe, target_kcal: found.target_kcal,
                                      eaten_on: found.planned_on, meal_type: found.meal_type)
        unless log.success?
          log.entry.errors.full_messages.each { |m| found.errors.add(:base, m) }
          next Result.new(entry: found, success: false)
        end

        Result.new(entry: found, food_log_entry: log.entry, success: found.update(food_log_entry: log.entry))
      end
    end
  end
end
