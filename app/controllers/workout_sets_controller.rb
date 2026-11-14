# Starts (or extends) the open workout with a set of one exercise, from the exercise page.
class WorkoutSetsController < ApplicationController
  def create
    set = Workouts::AddSet.call(user: Current.user, exercise_id: params[:exercise_id])
    return redirect_to(catalog_exercises_path, alert: t("workouts.errors.exercise"), status: :see_other) if set.nil?

    redirect_to workout_path(set.workout, anchor: "ex-#{set.exercise_id}"), status: :see_other
  end
end
