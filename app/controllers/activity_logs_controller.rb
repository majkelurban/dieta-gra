# Timed sport entries of today, added from the Activity tab.
class ActivityLogsController < ApplicationController
  def create
    result = Activities::Record.call(user: Current.user, sport: params[:sport], minutes: params[:quick].presence || params[:minutes],
                                     date: FoodLog::Entries.today_for(Current.user))
    redirect_to exercises_path, status: :see_other,
                **(result.success? ? { notice: t("activity.saved") } : { alert: t("activity.errors.#{result.error}") })
  end

  def destroy
    Current.user.activity_logs.find_by(id: params[:id])&.destroy
    redirect_to exercises_path, notice: t("activity.removed"), status: :see_other
  end
end
