# Actions on single plan entries.
class PlanEntriesController < ApplicationController
  MAX_PORTIONS = 30

  # The meal of a plan entry: photo, ingredients as they are now, steps and the actions.
  def show
    entry = Current.user.meal_plan_entries.find(params[:id])
    @detail = MealPlans::EntryDetail.call(user: Current.user, entry:)
    raise ActiveRecord::RecordNotFound if %i[not_found product_entry].include?(@detail.error)

    # Only for the ingredient list: how many portions the user cooks at once. Nothing is stored.
    @portions = params[:portions].to_s.to_i.clamp(1, MAX_PORTIONS)
    @today = FoodLog::Entries.today_for(Current.user)
    @rating = entry.recipe && Current.user.recipe_ratings.find_by(recipe_id: entry.recipe_id) if entry.eaten?
    @variants = entry.eaten? ? [] : Recipes::KcalVariants.call(recipe: @detail.recipe, exclude: entry.excluded_ingredient_ids).variants if @detail.success?
  end

  # Rates the recipe of an eaten meal (-1 / 0 / 1); a repeated tap changes the rating.
  def rate
    entry = Current.user.meal_plan_entries.find(params[:id])
    score = /\A-?[01]\z/.match?(params[:score].to_s) ? params[:score].to_s.to_i : nil
    if entry.recipe.nil? || !entry.eaten? || score.nil?
      return redirect_to plan_entry_path(entry), alert: t("flash.plan.rate_failed"), status: :see_other
    end

    result = Recipes::Rate.call(user: Current.user, recipe: entry.recipe, score:)
    flash_type = result.success? ? { notice: t("flash.plan.rated") } : { alert: t("flash.plan.rate_failed") }
    redirect_to plan_entry_path(entry), **flash_type, status: :see_other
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

  # Leaves an ingredient out of this meal (or puts it back with restore=1). The recipe is untouched.
  def ingredient
    entry = Current.user.meal_plan_entries.find(params[:id])
    result = MealPlans::ExcludeIngredient.call(user: Current.user, entry:, ingredient_id: params[:ingredient_id].to_s,
                                               restore: params[:restore].to_s == "1")
    back = plan_entry_path(entry, portions: params[:portions].presence)
    if result.success?
      redirect_to back, status: :see_other
    else
      key = result.entry.errors.of_kind?(:base, :last_ingredient) ? "flash.plan.ingredient_last" : "flash.plan.ingredient_failed"
      redirect_to back, alert: t(key), status: :see_other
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

  # Marks every not yet eaten entry of one meal slot (day + meal type) as eaten, in one tap.
  def eat_all
    date = FoodLog::Entries.parse_date(params[:date]) rescue nil
    meal = params[:meal_type].to_s
    today = FoodLog::Entries.today_for(Current.user)
    return redirect_to root_path, alert: t("flash.plan.eat_failed"), status: :see_other if date.nil? || date > today || Recipe::MEAL_TYPES.exclude?(meal)

    entries = Current.user.meal_plan_entries.where(planned_on: date, meal_type: meal, food_log_entry_id: nil).order(:position, :id)
    results = entries.map { |e| MealPlans::MarkEaten.call(user: Current.user, entry: e) }
    failed = results.count { !_1.success? }
    shortfalls = results.flat_map { _1.shortfalls.to_a }.map { _1.product.name }.uniq
    back = root_path(date:)
    if failed.positive?
      redirect_to back, alert: t("flash.plan.eat_failed"), status: :see_other
    elsif shortfalls.any?
      redirect_to back, notice: t("flash.plan.eaten_with_shortfalls", items: shortfalls.to_sentence), status: :see_other
    else
      redirect_to back, notice: t("flash.plan.eaten"), status: :see_other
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
    date = FoodLog::Entries.parse_date(params[:back])
    return root_path(date:) if date

    # Acting from the plan itself: go back to the exact same URL, so Turbo morphs in place (no jump to the top).
    from_plan = plan_referer
    from_plan || root_path(date: entry.planned_on)
  end

  # Path (with query) of the plan page the request came from, or nil.
  def plan_referer
    uri = URI.parse(request.referer.to_s)
    return nil unless uri.host == request.host && uri.path == root_path

    [ uri.path, uri.query ].compact.join("?")
  rescue URI::InvalidURIError
    nil
  end

  def eaten_notice(result)
    return t("flash.plan.eaten") if result.shortfalls.empty?

    t("flash.plan.eaten_with_shortfalls", items: result.shortfalls.map { _1.product.name }.to_sentence)
  end
end
