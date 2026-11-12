# Main tab of the app: the plan and the food log of one day (?date=YYYY-MM-DD, default today).
class PlanController < ApplicationController
  def show
    @day = MealPlans::DayView.call(user: Current.user, date: params[:date])
    redirect_to root_path, alert: t("flash.plan.invalid_date") unless @day.success?
  end
end
