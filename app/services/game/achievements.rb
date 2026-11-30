module Game
  # The badge catalogue and the check that hands them out. Badges are computed from existing data, only the earned ones
  # are stored (UserAchievement) and they are never taken back: no penalties. They pay no XP.
  # Called after every award (Game::Hooks.sync) and after the bosses are rebuilt; a no-op when the module is off. Safe to call
  # any number of times; it stops early when everything is earned and evaluates only the badges still pending.
  class Achievements
    Badge = Data.define(:slug, :rarity, :hidden, :rule)

    RARITIES = %i[common rare epic legendary].freeze

    # Literal strings so Tailwind sees them.
    RARITY_CLASSES = {
      common: "border-line bg-surface-2",
      rare: "border-blue-400/60 bg-blue-400/10",
      epic: "border-violet-400/60 bg-violet-400/10",
      legendary: "border-accent bg-accent/10"
    }.freeze

    # rule: a lambda receiving the Facts of the user, returning true when earned. Thresholds are starting guesses.
    CATALOGUE = [
      Badge.new("first_meal", :common, false, ->(f) { f.meals >= 1 }),
      Badge.new("meals_50", :common, false, ->(f) { f.meals >= 50 }),
      Badge.new("meals_200", :rare, false, ->(f) { f.meals >= 200 }),
      Badge.new("meals_500", :epic, false, ->(f) { f.meals >= 500 }),
      Badge.new("streak_7", :common, false, ->(f) { f.best_streak >= 7 }),
      Badge.new("streak_30", :rare, false, ->(f) { f.best_streak >= 30 }),
      Badge.new("streak_100", :legendary, false, ->(f) { f.best_streak >= 100 }),
      Badge.new("first_list", :common, false, ->(f) { f.kind_count("list_finished") >= 1 }),
      Badge.new("first_workout", :common, false, ->(f) { f.kind_count("workout_finished") >= 1 }),
      Badge.new("workouts_10", :rare, false, ->(f) { f.kind_count("workout_finished") >= 10 }),
      Badge.new("records_10", :epic, false, ->(f) { f.kind_count("personal_record") >= 10 }),
      Badge.new("weigh_ins_10", :common, false, ->(f) { f.kind_count("measurement") >= 10 }),
      Badge.new("waist_minus_5", :epic, false, ->(f) { f.waist_change <= -5 }),
      Badge.new("first_boss", :rare, false, ->(f) { f.bosses_defeated >= 1 }),
      Badge.new("bosses_5", :epic, false, ->(f) { f.bosses_defeated >= 5 }),
      Badge.new("level_10", :rare, false, ->(f) { f.level >= 10 }),
      Badge.new("night_owl", :rare, true, ->(f) { f.night_meals >= 1 }),
      Badge.new("first_cheat", :common, true, ->(f) { f.cheats >= 1 })
    ].freeze

    BY_SLUG = CATALOGUE.index_by(&:slug).freeze

    # Everything the rules look at, each fact read lazily once.
    class Facts
      COUNTED_KINDS = %w[list_finished workout_finished personal_record measurement].freeze

      def initialize(user)
        @user = user
      end

      def meals = @meals ||= @user.food_log_entries.where(kind: %w[recipe product]).count

      def cheats = @cheats ||= @user.food_log_entries.where(kind: "cheat").count

      def best_streak = @best_streak ||= Streak.call(user: @user).best

      def kind_count(kind) = counts.fetch(kind, 0)

      def bosses_defeated = @bosses_defeated ||= @user.game_bosses.defeated.where.not(mode: "maintain").count

      def level = @level ||= @user.game_profile&.level.to_i

      def waist_change = @waist_change ||= (Measurements::Compare.call(user: @user)[:waist_cm]&.fetch(:delta) || 0)

      # Meals logged between 23:00 and 04:59 by the user's own clock (the time the entry was made, not the day it is for).
      def night_meals
        @night_meals ||= @user.food_log_entries.where(kind: %w[recipe product])
          .where("EXTRACT(HOUR FROM created_at AT TIME ZONE 'UTC' AT TIME ZONE ?) NOT BETWEEN 5 AND 22", @user.time_zone).count
      end

      private

      def counts = @counts ||= @user.game_events.where(kind: COUNTED_KINDS).group(:kind).count
    end

    # Returns the badges earned by this call.
    def self.call(...) = new(...).call

    def initialize(user:)
      @user = user
    end

    def call
      return [] unless @user&.module_enabled?(:gamification)

      have = @user.achievements.pluck(:slug).to_set
      return [] if have.size >= CATALOGUE.size

      facts = Facts.new(@user)
      today = FoodLog::Entries.today_for(@user)
      CATALOGUE.filter_map do |badge|
        next if have.include?(badge.slug) || !badge.rule.call(facts)

        grant(badge, today)
      end
    end

    private

    def grant(badge, today)
      UserAchievement.transaction(requires_new: true) { @user.achievements.create!(slug: badge.slug, earned_on: today) }
      Current.badges_gained = Array(Current.badges_gained) + [ badge.slug ]
      badge
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      nil
    end
  end
end
