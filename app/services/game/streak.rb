module Game
  # Streak of days, computed from the daily quest events (nothing extra is stored, so undoing an entry fixes it).
  # A day counts when the meals quest is done and at least min(3, daily quests the user has) daily quests are done.
  # Freezes: +1 for every 7 days of a streak, at most 2 in stock, spent automatically on a missed day so the streak
  # survives. No penalties: a broken streak just starts again, the best one is kept. Today never breaks anything,
  # it only adds a day once it is done.
  class Streak
    MIN_QUESTS = 3
    PAST_MIN_QUESTS = 2
    FREEZE_EVERY = 7
    MAX_FREEZES = 5
    CHEAT_EVERY = 14
    MAX_CHEATS = 3

    Result = Data.define(:current, :best, :freezes, :today_done, :required, :cheats)

    def self.call(...) = new(...).call

    def initialize(user:, today: FoodLog::Entries.today_for(user))
      @user = user
      @today = today
    end

    def call
      events = @user.game_events.where(kind: "quest_daily")
      done = events.group(:occurred_on).count
      meals = events.where("key LIKE ?", "quest:daily:%:meals").group(:occurred_on).count
      required = [ MIN_QUESTS, Quests.daily(@user, @today).size ].min
      # Past days are judged by the lowest bar, so adding a supplement later does not rewrite history.
      past_required = [ required, PAST_MIN_QUESTS ].min
      qualifies = ->(day) { meals.key?(day) && done[day].to_i >= (day == @today ? required : past_required) }
      first = done.keys.min
      return Result.new(0, 0, 0, false, required, 0) unless first

      used = @user.food_log_entries.where(kind: "cheat").group(:eaten_on).count
      streak = best = freezes = run = cheats = 0
      (first...@today).each do |day|
        if qualifies.(day)
          streak, run, freezes, cheats = advance(streak, run, freezes, cheats)
        elsif freezes.positive? && streak.positive?
          freezes -= 1
        else
          streak = run = 0
        end
        cheats = [ cheats - used.fetch(day, 0), 0 ].max
        best = [ best, streak ].max
      end
      today_done = qualifies.(@today)
      streak, _, freezes, cheats = advance(streak, run, freezes, cheats) if today_done
      cheats = [ cheats - used.fetch(@today, 0), 0 ].max
      Result.new(streak, [ best, streak ].max, freezes, today_done, required, cheats)
    end

    private

    # A cheat meal comes every CHEAT_EVERY days of the streak (counted by the streak length, not by the freeze run).
    def advance(streak, run, freezes, cheats)
      streak += 1
      run += 1
      if run >= FREEZE_EVERY
        run = 0
        freezes = [ freezes + 1, MAX_FREEZES ].min
      end
      cheats = [ cheats + 1, MAX_CHEATS ].min if (streak % CHEAT_EVERY).zero?
      [ streak, run, freezes, cheats ]
    end
  end
end
