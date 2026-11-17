# The workout screen: one form for the whole open workout, so nothing typed is lost.
class WorkoutsController < ApplicationController
  def create
    redirect_to workout_path(Workouts::Start.call(user: Current.user, template: Current.user.workout_templates.find_by(id: params[:template_id]))), status: :see_other
  end

  def show
    @workout = Current.user.workouts.find(params[:id])
    @groups = @workout.sets.includes(:exercise).group_by(&:exercise)
    @screen = Workouts::ScreenData.call(user: Current.user, workout: @workout, exercises: @groups.keys)
    @catalog = Exercises::Search.call(user: Current.user).group_by(&:muscle_group) if @workout.open?
  end

  def update
    workout = Current.user.workouts.find(params[:id])
    result = Workouts::Save.call(user: Current.user, workout:, sets: sets_param, toggle: params[:toggle], add: params[:add],
                                 remove_last: params[:remove_last], finish: params[:finish].present?)
    return head :no_content if params[:autosave].present?

    case result.outcome
    when :ok
      flash[:alert] = t("workouts.errors.values") if result.invalid
      redirect_to workout_path(workout, anchor: (result.exercise_id ? "ex-#{result.exercise_id}" : nil)), status: :see_other
    else
      redirect_to exercises_path, status: :see_other, notice: t("workouts.finished.#{result.outcome}")
    end
  end

  private

  def sets_param
    raw = params.permit(sets: {})[:sets]
    raw.respond_to?(:to_h) ? raw.to_h : {}
  end
end
