module Game
  # The ONE place where the rest of the app tells the game that something happened. Each hook is safe: a gamification bug
  # must never break logging food or finishing a workout, so errors are reported and swallowed. Awarding is a no-op when
  # the user has the module off (Game::Award). Undoing always works (Game::Revoke).
  module Hooks
    class << self
      def meal_logged(entry)
        kind = entry.kind == "product" ? :product_logged : :meal_eaten
        award(entry.user, kind, "food:#{entry.id}", entry.eaten_on)
      end

      def food_removed(entry) = revoke(entry.user, "food:#{entry.id}", entry.eaten_on)

      def rated(user, rating) = award(user, :meal_rated, "rating:#{rating.id}", today(user))

      def supplement_taken(user, log) = award(user, :supplement_taken, "supplement:#{log.id}", log.taken_on)

      def supplement_undone(user, log) = revoke(user, "supplement:#{log.id}", log.taken_on)

      def set_logged(user, set)
        key = "set:#{set.id}"
        set.completed ? award(user, :set_logged, key, set.workout.performed_on) : revoke(user, key, set.workout.performed_on)
      end

      def set_removed(user, set) = revoke(user, "set:#{set.id}", set.workout.performed_on)

      def workout_finished(workout) = award(workout.user, :workout_finished, "workout:#{workout.id}", workout.performed_on)

      def personal_record(user, record, workout) = award(user, :personal_record, "record:#{record.id}:#{workout.id}", workout.performed_on)

      def measurement(user, measurement)
        award(user, :measurement, "measurement:#{measurement.measured_on}", measurement.measured_on)
        bosses(user)
      end

      # Builds or rebuilds the bosses after a goal change and defeats the ones the weight has passed. No-op with the module off.
      def bosses(user)
        return unless user&.module_enabled?(:gamification)

        safely { Bosses.call(user:) }
        safely { Achievements.call(user:) }
      end

      # Half of the steps goal pays 10 XP, the whole goal 20. Recounted on every save, so correcting steps down takes XP back.
      def steps(user, log)
        goal = user.user_goal&.steps_goal.to_i
        xp = if goal <= 0 then 0
        elsif log.steps >= goal then Rules::XP[:steps_goal]
        elsif log.steps * 2 >= goal then Rules::XP[:steps_goal] / 2
        else 0
        end
        award(user, :steps_goal, "steps:#{log.logged_on}", log.logged_on, xp:)
      end

      def list_finished(user, list) = award(user, :list_finished, "list:#{list.id}", today(user))

      private

      def today(user) = FoodLog::Entries.today_for(user)

      def award(user, kind, key, date, **opts)
        safely do
          Award.call(user:, kind:, key:, date:, **opts)
          sync(user, date)
        end
      end

      def revoke(user, key, date = nil)
        safely do
          Revoke.call(user:, key:)
          sync(user, date, badges: false)
        end
      end

      # Quests of the day the change belongs to and of today (a past-day edit must not leave stale quest XP).
      def sync(user, date, badges: true)
        [ date, today(user) ].compact.uniq.each { SyncQuests.call(user:, date: _1) }
        safely { Achievements.call(user:) } if badges
      end

      def safely
        yield
      rescue StandardError => e
        Rails.error.report(e, handled: true, context: { source: "game" })
        nil
      end
    end
  end
end
