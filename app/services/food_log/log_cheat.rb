module FoodLog
  # Logs a cheat meal: the user ate what they wanted, so the entry has no recipe or product. It counts as a correct meal
  # (meals quest, streak, meal XP). Needs one cheat meal in stock (Game::Streak, earned from the streak, never negative).
  # `kcal` is optional (0 when unknown). Only for today (a backdated cheat would dodge the stock accounting and could rescue a missed day).
  # Failures: :user required, :meal_type invalid, :no_cheats, :only_today, date errors.
  class LogCheat
    def self.call(...) = new(...).call

    def initialize(user:, meal_type:, eaten_on: nil, kcal: nil)
      @user = user
      @meal_type = meal_type
      @eaten_on = eaten_on
      @kcal = kcal
    end

    def call
      entry = FoodLogEntry.new(kind: "cheat", meal_type: @meal_type)
      return Entries.failure(entry, :user, :required) if @user.nil?

      date, date_error = Entries.resolve_date(@user, @eaten_on)
      return Entries.date_failure(entry, date, date_error) if date_error
      return Entries.failure(entry, :base, :only_today) unless date == Entries.today_for(@user)

      @user.with_lock do
        next Entries.failure(entry, :base, :no_cheats) unless Game::Streak.call(user: @user).cheats.positive?

        kcal = @kcal.is_a?(Numeric) && @kcal.finite? ? @kcal.to_d.clamp(0, 100_000).round(1) : 0
        entry.assign_attributes(user: @user, name: I18n.t("food_log.cheat_name"), grams: 1, eaten_on: date, kcal:, protein: 0, fat: 0, carbs: 0, fiber: 0)
        Entries.save(entry)
      end
    end
  end
end
