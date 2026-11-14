# Main tab of the app: the plan and the food log of one day (?date=YYYY-MM-DD, default today).
class PlanController < ApplicationController
  def show
    @day = MealPlans::DayView.call(user: Current.user, date: params[:date])
    return redirect_to root_path, alert: t("flash.plan.invalid_date") unless @day.success?

    @week = FoodLog::WeekSummary.call(user: Current.user, date: @day.date)
    @copyable = MealPlanEntry.where(user_id: Current.user.id, planned_on: @day.date - 1).distinct.pluck(:meal_type)
    @overdue = MealPlans::Overdue.call(user: Current.user)
  end
end
