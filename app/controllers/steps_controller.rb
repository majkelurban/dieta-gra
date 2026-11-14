# Manual step entry for a day (the ring lives on the Plan screen). Work is done by Steps::Record.
class StepsController < ApplicationController
  def create
    date = FoodLog::Entries.parse_date(params[:date]) || Date.current
    result = Steps::Record.call(user: Current.user, steps: params[:steps], date:)
    back = params[:back] == "today" ? root_path : plan_path(date: date.iso8601)
    redirect_to back, status: :see_other,
                **(result.success? ? { notice: t("steps.saved") } : { alert: t("steps.errors.#{result.error}") })
  end
end
