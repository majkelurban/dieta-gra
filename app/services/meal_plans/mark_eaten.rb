module MealPlans
  # Marks a plan entry as eaten: logs ONE portion through FoodLog::LogRecipe (or, for a product
  # entry, the planned grams through FoodLog::LogProduct) on the day the meal
  # was planned for (so a forgotten meal marked the next day lands on its own day), using the
  # entry's meal type and target kcal, and links the log entry back. The plan entry row is
  # locked, so double clicks and races cannot log the meal twice; if the link cannot be saved,
  # the log entry is rolled back too. Once eaten, its pantry reservations are dropped and
  # the pantry is reduced by what the meal used (Pantry::Consume); `shortfalls` lists what the
  # pantry did not cover. Eating does not need the pantry to cover the meal. A product entry takes
  # nothing from the pantry (Pantry::Needs is empty for it), as when a product is logged on its own.
  #
  # Returns a MealPlans::Result with `entry` and `food_log_entry`. Failures: unknown entry, already
  # eaten, and anything LogRecipe/LogProduct refuses (future day, invisible recipe,
  # uncalculable recipe): its messages are copied to `entry.errors[:base]`.
  class MarkEaten
    def self.call(...) = new(...).call

    def initialize(user:, entry:)
      @user = user
      @entry = entry
    end

    def call
      return Support.failure(MealPlanEntry.new, :base, :not_found) if @user.nil? || @entry.nil?

      # Pantry rows first, then the entry: the same order as Pantry::Allocate, so they cannot deadlock.
      ActiveRecord::Base.transaction(requires_new: true) do
        Pantry::Support.lock_items(@user).pluck(:id)
        mark
      end
    end

    private

    def mark
      Support.with_locked_entry(@user, @entry) do |found|
        next Support.failure(found, :base, :already_eaten) if found.eaten?

        log = log_entry(found)
        unless log.success?
          log.entry.errors.full_messages.each { |m| found.errors.add(:base, m) }
          next Result.new(entry: found, success: false)
        end

        saved = found.update(food_log_entry: log.entry)
        next Result.new(entry: found, food_log_entry: log.entry, success: false) unless saved

        # The meal is eaten: its reservations are over and the pantry gives up what was used.
        PantryAllocation.where(meal_plan_entry_id: found.id).delete_all
        consumed = Pantry::Consume.call(user: @user, entry: found)
        Result.new(entry: found, food_log_entry: log.entry, shortfalls: consumed.shortfalls, success: true)
      end
    end

    # A product entry is logged like a product eaten on its own (FoodLog::LogProduct).
    def log_entry(found)
      if found.product?
        FoodLog::LogProduct.call(user: @user, product: found.product, grams: found.grams,
                                 eaten_on: found.planned_on, meal_type: found.meal_type)
      else
        FoodLog::LogRecipe.call(user: @user, recipe: found.recipe, target_kcal: found.target_kcal,
                                eaten_on: found.planned_on, meal_type: found.meal_type,
                                exclude: found.excluded_ingredient_ids)
      end
    end
  end
end
