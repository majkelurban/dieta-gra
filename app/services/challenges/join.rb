module Challenges
  # A user joins a visible challenge that has not ended. Joining twice returns the same participation.
  # Errors: :user_required, :not_found, :ended.
  class Join
    Result = Data.define(:participation, :error) do
      def success? = error.nil?
    end

    def self.call(user:, challenge_id:)
      return Result.new(nil, :user_required) if user.nil?

      challenge = Challenge.visible_to(user).find_by(id: challenge_id.to_s)
      return Result.new(nil, :not_found) if challenge.nil?
      return Result.new(nil, :ended) if challenge.ends_on < FoodLog::Entries.today_for(user)

      p = ChallengeParticipation.find_or_create_by!(user:, challenge:) { _1.joined_at = Time.current }
      Result.new(p, nil)
    rescue ActiveRecord::RecordNotUnique
      Result.new(ChallengeParticipation.find_by(user:, challenge:), nil)
    end
  end

  # Counts the qualifying days. Anti-cheat lives here, not in the log: an entry counts only when it was created on the
  # day it is dated for (user's time zone) and not before joining, so back-dated entries never help.
  # Stores progress and sets finished_at the first time the goal is reached. Returns a Progress.
  class Progress
    Result = Data.define(:days_ok, :days_required, :days, :finished) do
      def percent = [ (days_ok * 100.0 / days_required).floor, 100 ].min
    end

    def self.call(participation)
      ch = participation.challenge
      user = participation.user
      zone = ActiveSupport::TimeZone[user.time_zone] || Time.find_zone!("UTC")
      today = FoodLog::Entries.today_for(user)
      joined = participation.joined_at.in_time_zone(zone).to_date
      from = [ ch.starts_on, joined ].max
      to = [ ch.ends_on, today ].min
      days = {}
      if from <= to
        rows = FoodLogEntry.where(user_id: user.id, eaten_on: from..to).where(created_at: participation.joined_at..).pluck(:eaten_on, :created_at, ch.metric.to_sym)
        rows.each do |eaten_on, created_at, value|
          next unless created_at.in_time_zone(zone).to_date == eaten_on

          days[eaten_on] = (days[eaten_on] || 0) + value
        end
      end
      ok = days.select { |_, total| ch.comparator == "min" ? total >= ch.threshold : (total <= ch.threshold && total.positive?) }.keys.sort
      finished = ok.size >= ch.days_required
      attrs = { progress: { "days_ok" => ok.size, "dates" => ok.map(&:iso8601) } }
      attrs[:finished_at] = Time.current if finished && participation.finished_at.nil?
      participation.with_lock do
        attrs[:finished_at] = participation.finished_at if participation.finished_at
        participation.update!(attrs) if participation.progress != attrs[:progress] || participation.finished_at != attrs[:finished_at]
      end
      Result.new(ok.size, ch.days_required, ok, finished)
    end
  end
end
