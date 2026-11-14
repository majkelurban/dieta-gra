# Copies one slot (or the whole day) of any day (`from`, default: the previous day) into the viewed day.
# The work itself is MealPlans::CopyDay.
class DayCopiesController < ApplicationController
  def create
    to = FoodLog::Entries.parse_date(params[:date].to_s)
    return redirect_to plan_path, alert: t("flash.plan.invalid_date"), status: :see_other if to.nil?

    from = params[:from].present? ? FoodLog::Entries.parse_date(params[:from].to_s) : to - 1
    return redirect_to plan_path(date: to), alert: t("flash.plan.invalid_date"), status: :see_other if from.nil?

    meal = params[:meal_type].to_s
    result = MealPlans::CopyDay.call(user: Current.user, from:, to:, meal_types: meal.empty? ? nil : [ meal ])
    if result.success? && result.entries.any?
      redirect_to plan_path(date: to), notice: t("flash.plan.copied", count: result.entries.size, date: I18n.l(from, format: :short_date)), status: :see_other
    elsif result.error == :invalid_date
      redirect_to plan_path, alert: t("flash.plan.invalid_date"), status: :see_other
    else
      redirect_to plan_path(date: to), alert: t("flash.plan.copy_failed"), status: :see_other
    end
  end
end
