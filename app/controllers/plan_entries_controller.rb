# Actions on single plan entries.
class PlanEntriesController < ApplicationController
  def eat
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::MarkEaten.call(user: Current.user, entry:)
    back = back_path(entry)

    if result.success?
      redirect_to back, notice: eaten_notice(result)
    elsif result.entry.errors.of_kind?(:base, :already_eaten)
      redirect_to back # a double tap: the meal is logged already, nothing to report
    else
      redirect_to back, alert: t("flash.plan.eat_failed")
    end
  end

  def uneat
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::UnmarkEaten.call(user: Current.user, entry:)
    redirect_to back_path(entry),
                result.success? ? { notice: t("flash.plan.uneaten") } : { alert: t("flash.plan.uneat_failed") }
  end

  def remove
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::RemoveEntry.call(user: Current.user, entry:)
    redirect_to back_path(entry), result.success? ? { notice: t("flash.plan.removed") } : { alert: t("flash.plan.remove_failed") }
  end

  private

  # Back to the day the user was looking at (`back` param, e.g. when resolving an overdue entry
  # from today's screen), otherwise to the entry's own day.
  def back_path(entry)
    root_path(date: FoodLog::Entries.parse_date(params[:back]) || entry.planned_on)
  end

  def eaten_notice(result)
    return t("flash.plan.eaten") if result.shortfalls.empty?

    t("flash.plan.eaten_with_shortfalls", items: result.shortfalls.map { _1.product.name }.to_sentence)
  end
end
