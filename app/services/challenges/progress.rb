module Challenges
  # Counts the qualifying days of a participation. Anti-cheat lives here, not in the log: an entry counts only when it
  # was created on the day it is dated for (user's time zone) and not before joining, so back-dated entries never help.
  # `call` only computes (no writes, so a GET can use it); Challenges::Refresh stores the outcome and `stored` reads it.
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
      Result.new(ok.size, ch.days_required, ok, ok.size >= ch.days_required)
    end

    # What Refresh stored last time: no queries beyond the participation itself.
    def self.stored(participation)
      stored = participation.progress.is_a?(Hash) ? participation.progress : {}
      dates = Array(stored["dates"]).filter_map { |s| Date.iso8601(s) if s.is_a?(String) }
      Result.new(dates.size, participation.challenge.days_required, dates, participation.finished?)
    end
  end
end
