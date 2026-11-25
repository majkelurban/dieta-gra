# Spends one cheat meal: logs a diary entry without a recipe or product that counts as a correct meal.
# The work is FoodLog::LogCheat; the stock is Game::Streak#cheats.
class CheatMealsController < ApplicationController
  def create
    date = params[:date].blank? ? FoodLog::Entries.today_for(Current.user) : FoodLog::Entries.parse_date(params[:date].to_s)
    meal_type = params[:meal_type].to_s
    raise ActiveRecord::RecordNotFound if date.nil? || !Recipe::MEAL_TYPES.include?(meal_type)

    result = FoodLog::LogCheat.call(user: Current.user, meal_type:, eaten_on: date)
    if result.success?
      redirect_to root_path(date:), notice: t("flash.cheat_meals.logged"), status: :see_other
    else
      key = if result.entry.errors.of_kind?(:base, :no_cheats) then "flash.cheat_meals.none"
      elsif result.entry.errors.of_kind?(:base, :only_today) then "flash.cheat_meals.only_today"
      else "flash.cheat_meals.failed"
      end
      redirect_to root_path(date:), alert: t(key), status: :see_other
    end
  end
end
