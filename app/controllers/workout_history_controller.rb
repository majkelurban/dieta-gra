class WorkoutHistoryController < ApplicationController
  def index
    @today = FoodLog::Entries.today_for(Current.user)
    @weeks = Workouts::WeekSummary.call(user: Current.user, today: @today)
    @workouts = Current.user.workouts.finished.includes(sets: :exercise).order(performed_on: :desc, started_at: :desc).limit(30)
  end
end
