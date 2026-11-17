module Challenges
  # Recomputes and stores the progress of every running challenge the user takes part in. Called after the food log
  # changes (entry saved or removed), so reading the challenge screen never writes. finished_at is set the first time
  # the goal is reached and never cleared afterwards.
  class Refresh
    def self.call(user:)
      return if user.nil?

      today = FoodLog::Entries.today_for(user)
      user.challenge_participations.joins(:challenge).where(challenges: { ends_on: (today - 1).. }).includes(:challenge, :user).find_each do |part|
        result = Progress.call(part)
        progress = { "days_ok" => result.days_ok, "dates" => result.days.map(&:iso8601) }
        part.with_lock do
          finished_at = part.finished_at || (Time.current if result.finished)
          part.update!(progress:, finished_at:) if part.progress != progress || part.finished_at != finished_at
        end
      end
    end
  end
end
