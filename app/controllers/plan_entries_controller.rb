# Actions on single plan entries.
class PlanEntriesController < ApplicationController
  # The meal of a plan entry: photo, ingredients as they are now, steps and the actions.
  def show
    entry = Current.user.meal_plan_entries.find(params[:id])
    @detail = MealPlans::EntryDetail.call(user: Current.user, entry:)
    raise ActiveRecord::RecordNotFound if %i[not_found product_entry].include?(@detail.error)

    @today = FoodLog::Entries.today_for(Current.user)
    @variants = entry.eaten? ? [] : Recipes::KcalVariants.call(recipe: @detail.recipe).variants if @detail.success?
  end

  # Picks another ready-made kcal variant of a not yet eaten meal; only the offered targets are accepted.
  def variant
    entry = Current.user.meal_plan_entries.find(params[:id])
    # "base" is the recipe as stored; a missing or malformed value is refused, never read as "base".
    raw = params[:target_kcal].to_s
    target = raw == "base" ? nil : BigDecimal(raw, exception: false)
    return redirect_to plan_entry_path(entry), alert: t("flash.plan.variant_invalid"), status: :see_other if raw.empty? || (raw != "base" && target.nil?)

    result = MealPlans::ChangeVariant.call(user: Current.user, entry:, target_kcal: target)
    if result.success?
      notice = target ? t("flash.plan.variant_saved", kcal: target.to_i) : t("flash.plan.variant_base_saved")
      redirect_to plan_entry_path(entry), notice:, status: :see_other
    else
      alert = result.entry.errors.of_kind?(:base, :invalid_target) ? "flash.plan.variant_invalid" : "flash.plan.variant_failed"
      redirect_to plan_entry_path(entry), alert: t(alert), status: :see_other
    end
  end

  def eat
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::MarkEaten.call(user: Current.user, entry:)
    back = back_path(entry)

    if result.success?
      redirect_to back, notice: eaten_notice(result), status: :see_other
    elsif result.entry.errors.of_kind?(:base, :already_eaten)
      redirect_to back, status: :see_other # a double tap: the meal is logged already, nothing to report
    else
      redirect_to back, alert: t("flash.plan.eat_failed"), status: :see_other
    end
  end

  def uneat
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::UnmarkEaten.call(user: Current.user, entry:)
    redirect_to back_path(entry), status: :see_other,
                **(result.success? ? { notice: t("flash.plan.uneaten") } : { alert: t("flash.plan.uneat_failed") })
  end

  def remove
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::RemoveEntry.call(user: Current.user, entry:)
    # 303: Turbo sends a real DELETE, which a plain 302 would repeat on the target page.
    redirect_to back_path(entry), status: :see_other,
                **(result.success? ? { notice: t("flash.plan.removed") } : { alert: remove_alert(result) })
  end

  private

  def remove_alert(result)
    result.entry.errors.of_kind?(:base, :already_eaten) ? t("flash.plan.remove_eaten") : t("flash.plan.remove_failed")
  end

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
