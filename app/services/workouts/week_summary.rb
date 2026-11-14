module Workouts
  # Last `weeks` weeks (Monday-based, newest last): per week the days with a workout and the ticked volume.
  class WeekSummary
    Week = Data.define(:starts_on, :days, :volume)

    def self.call(user:, today:, weeks: 8)
      first = today.beginning_of_week - (weeks - 1).weeks
      done = user.workouts.finished.where(performed_on: first..today).includes(:sets).to_a
      (0...weeks).map do |i|
        from = first + i.weeks
        mine = done.select { (from..from + 6).cover?(_1.performed_on) }
        Week.new(starts_on: from, days: mine.map(&:performed_on).uniq.sort, volume: mine.sum(&:volume).round)
      end
    end
  end
end
