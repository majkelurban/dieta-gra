# "Przelicz do celu": pick the not yet eaten meals of a day, see what they would become so that
# the day lands on the calorie goal, then save. The work itself is MealPlans::FitToGoal.
class FitToGoalsController < ApplicationController
  before_action :load_day

  def new
    @selected = @items.values.flatten.map { _1.entry.id }
  end

  def create
    @selected = selected_ids
    apply = params[:apply] == "1"
    @result = MealPlans::FitToGoal.call(user: Current.user, date: @date, entry_ids: @selected, apply:,
                                        digest: (params[:digest].to_s if apply))
    if !@result.success?
      flash.now[:alert] = error_message(@result)
      render :new, status: :unprocessable_content
    elsif apply
      redirect_to plan_path(date: @date), notice: t("flash.fit.saved", count: @result.rows.size, kcal: @result.day_total.round), status: :see_other
    else
      render :preview
    end
  end

  private

  # Only meals that are not eaten and can be calculated are offered.
  def load_day
    @day = MealPlans::DayView.call(user: Current.user, date: params[:date].to_s.presence)
    raise ActiveRecord::RecordNotFound unless @day.success?

    @date = @day.date
    @items = @day.slots.transform_values { |items| items.reject(&:eaten?).reject { _1.entry.product? }.select(&:macros) }.reject { |_, items| items.empty? }
  end

  # A plain array of strings only; anything else counts as "nothing ticked". Capped, so a huge
  # request cannot build a huge query.
  def selected_ids
    ids = params[:entry_ids]
    return [] unless ids.is_a?(Array)

    ids.grep(String).first(MealPlans::FitToGoal::MAX_ENTRIES + 1)
  end

  def error_message(result)
    name = result.failed_entry&.display_name
    t("fit.errors.#{result.error}", name:, budget: [ result.budget.to_i, 0 ].max, total: result.day_total&.round)
  end
end
