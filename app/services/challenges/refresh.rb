module Challenges
  # Recomputes and stores the progress of every running challenge the user takes part in. Called after the food log
  # changes (entry saved or removed), so reading the challenge screen never writes. finished_at is set the first time
  # the goal is reached and never cleared afterwards. Progress of challenges that ended before yesterday is frozen.
  # Bookkeeping must never break logging a meal: a failure for one participation is logged and skipped.
  class Refresh
    def self.call(user:)
      return if user.nil?

      today = FoodLog::Entries.today_for(user)
      user.challenge_participations.joins(:challenge).where(challenges: { ends_on: (today - 1).. }).includes(:challenge).find_each do |part|
        part.association(:user).target = user
        refresh(part)
      rescue ActiveRecord::ActiveRecordError => e
        Rails.logger.error("Challenges::Refresh failed for participation #{part&.id}: #{e.class}")
      end
    end

    # Lock first, count inside the lock: a parallel save waits and then sees the other entry committed.
    def self.refresh(part)
      part.with_lock do
        result = Progress.call(part)
        progress = { "days_ok" => result.days_ok, "dates" => result.days.map(&:iso8601) }
        finished_at = part.finished_at || (Time.current if result.finished)
        part.update!(progress:, finished_at:) if part.progress != progress || part.finished_at != finished_at
      end
    end
    private_class_method :refresh
  end
end
