# Main tab of the app: the plan and the food log of one day (?date=YYYY-MM-DD, default today).
class PlanController < ApplicationController
  def show
    @day = MealPlans::DayView.call(user: Current.user, date: params[:date])
    return redirect_to root_path, alert: t("flash.plan.invalid_date") unless @day.success?

    @week = FoodLog::WeekSummary.call(user: Current.user, date: @day.date)
    @copy_days = MealPlans::CopyCandidates.call(user: Current.user, date: @day.date).days
    @overdue = MealPlans::Overdue.call(user: Current.user)
    @expiring = Pantry::Expiring.call(user: Current.user)
    @expiring_items = @expiring.expired + @expiring.expiring_soon
    @open_lists = Current.user.shopping_lists.where(status: "open").order(created_at: :desc).limit(3).to_a
    @use_up = Pantry::UseUpIdeas.call(user: Current.user, items: @expiring_items)
  end
end
