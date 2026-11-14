# The Activity tab: the exercise catalogue (global + own) and adding a private exercise.
class ExercisesController < ApplicationController
  FIELDS = %i[name muscle_group kind equipment instructions].freeze

  def index
    @open = Workouts::Current.call(user: Current.user)
    @today = FoodLog::Entries.today_for(Current.user)
    @burn = Energy::DailyBurn.call(user: Current.user, date: @today)
  end

  def catalog
    @group = Exercise::MUSCLE_GROUPS.include?(params[:group].to_s) ? params[:group].to_s : nil
    @query = params[:q].to_s.squish.first(100)
    @exercises = Exercises::Search.call(user: Current.user, query: @query, muscle_group: @group)
  end

  def show
    @exercise = Exercise.visible_to(Current.user).find(params[:id])
    @history = Workouts::ExerciseHistory.call(user: Current.user, exercise: @exercise)
    @open = Workouts::Current.call(user: Current.user)
  end

  def new
    @exercise = Exercise.new(kind: "reps")
  end

  def create
    result = Exercises::Create.call(user: Current.user, **exercise_params.to_h.symbolize_keys)
    if result.success?
      redirect_to catalog_exercises_path, notice: t("exercises.saved"), status: :see_other
    else
      @exercise = result.exercise
      render :new, status: :unprocessable_content
    end
  end

  private

  def exercise_params = params.expect(exercise: FIELDS)
end
