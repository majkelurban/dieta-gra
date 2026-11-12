# Actions on single plan entries.
class PlanEntriesController < ApplicationController
  def eat
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::MarkEaten.call(user: Current.user, entry:)

    if result.success?
      redirect_to root_path(date: entry.planned_on), notice: eaten_notice(result)
    else
      redirect_to root_path(date: entry.planned_on), alert: t("flash.plan.eat_failed")
    end
  end

  def uneat
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::UnmarkEaten.call(user: Current.user, entry:)
    redirect_to root_path(date: entry.planned_on),
                result.success? ? { notice: t("flash.plan.uneaten") } : { alert: t("flash.plan.uneat_failed") }
  end

  private

  def eaten_notice(result)
    return t("flash.plan.eaten") if result.shortfalls.empty?

    t("flash.plan.eaten_with_shortfalls", items: result.shortfalls.map { _1.product.name }.to_sentence)
  end
end
