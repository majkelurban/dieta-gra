# "Przelicz do celu": pick the not yet eaten meals of a day, see what they would become so that
# the day lands on the calorie goal, then save. The work itself is MealPlans::FitToGoal.
class FitToGoalsController < ApplicationController
  before_action :load_day

  def new
    @selected = @items.values.flatten.map { _1.entry.id }
  end

  def create
    @selected = Array(params[:entry_ids]).map(&:to_s)
    apply = params[:apply] == "1"
    @result = MealPlans::FitToGoal.call(user: Current.user, date: @date, entry_ids: @selected, apply:)
    if !@result.success?
      flash.now[:alert] = error_message(@result)
      render :new, status: :unprocessable_content
    elsif apply
      redirect_to root_path(date: @date), notice: t("flash.fit.saved", count: @result.rows.size, kcal: @result.day_total.round), status: :see_other
    else
      render :preview
    end
  end

  private

  # Only meals that are not eaten and can be calculated are offered.
  def load_day
    @day = MealPlans::DayView.call(user: Current.user, date: params[:date])
    raise ActiveRecord::RecordNotFound unless @day.success?

    @date = @day.date
    @items = @day.slots.transform_values { |items| items.reject(&:eaten?).select(&:macros) }.reject { |_, items| items.empty? }
  end

  def error_message(result)
    name = result.failed_entry&.recipe&.name
    t("fit.errors.#{result.error}", name:, budget: result.budget&.round)
  end
end
