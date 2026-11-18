# Main tab of the app: the plan and the food log of one day (?date=YYYY-MM-DD, default today).
class PlanController < ApplicationController
  def show
    @day = MealPlans::DayView.call(user: Current.user, date: params[:date])
    return redirect_to root_path, alert: t("flash.plan.invalid_date") unless @day.success?

    @open_workout = Workouts::Current.call(user: Current.user)
    @next_template = Workouts::NextTemplate.call(user: Current.user) unless @open_workout
    @week = FoodLog::WeekSummary.call(user: Current.user, date: @day.date)
    @copy_days = MealPlans::CopyCandidates.call(user: Current.user, date: @day.date).days
    @overdue = MealPlans::Overdue.call(user: Current.user)
    @expiring = Pantry::Expiring.call(user: Current.user)
    @expiring_items = @expiring.expired + @expiring.expiring_soon
    today = FoodLog::Entries.today_for(Current.user)
    @expiring_hidden = cookies[ExpiringDismissalsController::COOKIE] == today.iso8601
    @open_lists = Current.user.shopping_lists.where(status: "open").order(created_at: :desc).limit(3).to_a
    if Current.user.module_enabled?(:supplements) && @day.date <= today && @day.date >= today - Supplements::Toggle::WINDOW
      @supplements = Supplements::DayStatus.call(user: Current.user, date: @day.date)
    end
    @steps = Current.user.step_logs.find_by(logged_on: @day.date)&.steps
    @steps_goal = Current.user.user_goal&.steps_goal
    @weight = Current.user.body_measurements.where.not(weight_kg: nil).order(measured_on: :desc).limit(1).pick(:weight_kg, :measured_on)
    @burn = Energy::DailyBurn.call(user: Current.user, date: @day.date)
    @target = Energy::Target.call(user: Current.user, date: @day.date, burn: @burn)
    @use_up = Pantry::UseUpIdeas.call(user: Current.user, items: @expiring_items)
  end
end
