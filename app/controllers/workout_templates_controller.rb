class WorkoutTemplatesController < ApplicationController
  before_action :set_template, only: %i[edit update destroy]

  def index
    @templates = Current.user.workout_templates.includes(items: :exercise).order(:created_at)
  end

  def create
    template =
      if params[:workout_id].present?
        Workouts::TemplateFromWorkout.call(workout: Current.user.workouts.find(params[:workout_id]), name: params[:name])
      else
        Current.user.workout_templates.create(name: params[:name].to_s.squish.presence || t("workouts.templates.default_name"))
      end
    if template.persisted?
      redirect_to edit_workout_template_path(template), status: :see_other
    else
      redirect_to workout_templates_path, alert: t("workouts.templates.bad_name"), status: :see_other
    end
  end

  def edit
    @catalog = Exercises::Search.call(user: Current.user).group_by(&:muscle_group)
  end

  def update
    ok = Workouts::SaveTemplate.call(user: Current.user, template: @template, name: params[:name], sets: sets_param,
                                     add: params[:add], remove: params[:remove], up: params[:up], down: params[:down])
    flash[:alert] = t("workouts.templates.bad_name") unless ok
    redirect_to edit_workout_template_path(@template), status: :see_other
  end

  def destroy
    @template.destroy
    redirect_to workout_templates_path, notice: t("workouts.templates.deleted"), status: :see_other
  end

  private

  def set_template = @template = Current.user.workout_templates.find(params[:id])

  def sets_param
    raw = params.permit(sets: {})[:sets]
    raw.respond_to?(:to_h) ? raw.to_h : {}
  end
end
