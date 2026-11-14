class WorkoutSetsController < ApplicationController
  def create
    set = Workouts::AddSet.call(user: Current.user, exercise_id: params[:exercise_id])
    return redirect_to(exercises_path, alert: t("workouts.errors.exercise"), status: :see_other) if set.nil?

    redirect_to workout_path(set.workout), status: :see_other
  end

  def update
    set = Workouts::LogSet.call(user: Current.user, set_id: params[:id], weight: params[:weight], reps: params[:reps],
                                seconds: params[:seconds], distance_m: params[:distance_m], completed: params[:completed])
    return redirect_to(exercises_path, alert: t("workouts.errors.set"), status: :see_other) if set.nil?

    redirect_to workout_path(set.workout), status: :see_other, **(set.errors.any? ? { alert: t("workouts.errors.values") } : {})
  end

  def destroy
    set = WorkoutSet.joins(:workout).merge(Workout.open).find_by(id: params[:id], workouts: { user_id: Current.user.id })
    return redirect_to(exercises_path, status: :see_other) if set.nil?

    workout = set.workout
    set.destroy
    redirect_to workout_path(workout), status: :see_other
  end
end
