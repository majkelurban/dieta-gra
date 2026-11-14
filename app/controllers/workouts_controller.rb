# The workout screen: sets of the open (or a past) workout of the current user.
class WorkoutsController < ApplicationController
  def show
    @workout = Current.user.workouts.find(params[:id])
    @groups = @workout.sets.includes(:exercise).group_by(&:exercise)
  end

  def finish
    workout = Current.user.workouts.find(params[:id])
    result = Workouts::Finish.call(workout:)
    redirect_to exercises_path, status: :see_other, notice: t("workouts.finished.#{result}")
  end
end
