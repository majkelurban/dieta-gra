# The start screen: three rings and short cards for the current day. Work is done by Today::Overview.
class TodayController < ApplicationController
  def show
    @overview = Today::Overview.call(user: Current.user)
    redirect_to plan_path, alert: t("flash.plan.invalid_date") unless @overview.success?
  end
end
