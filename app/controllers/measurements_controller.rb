# Body measurements: quick weight entry, the full measurement, history, chart and goals. Work is done by Measurements:: services.
class MeasurementsController < ApplicationController
  RANGES = [ 30, 90, 365 ].freeze
  CHART_FIELDS = (%i[weight_kg body_fat_pct] + BodyMeasurement::CIRCUMFERENCES).freeze

  def index
    @field = CHART_FIELDS.find { _1.to_s == params[:field].to_s } || :weight_kg
    @days = RANGES.include?(params[:days].to_i) ? params[:days].to_i : 90
    @points = Measurements::Trend.call(user: Current.user, field: @field, days: @days)
    @recent = Current.user.body_measurements.order(measured_on: :desc).limit(10)
    @latest = @recent.first
    @since_start = Measurements::Compare.call(user: Current.user)
    @goal = Current.user.user_goal || Current.user.build_user_goal
    @form_day = Current.user.body_measurements.find_by(measured_on: FoodLog::Entries.today_for(Current.user))
  end

  def create
    date = FoodLog::Entries.parse_date(params[:measured_on]) || FoodLog::Entries.today_for(Current.user)
    fields = (params.permit(m: BodyMeasurement::FIELDS)[:m] || {}).to_h.symbolize_keys
    result = Measurements::Record.call(user: Current.user, date:, **fields)
    if result.success?
      redirect_to measurements_path, notice: t("measurements.saved"), status: :see_other
    else
      redirect_to measurements_path, alert: t("measurements.errors.#{result.error}"), status: :see_other
    end
  end

  def goals
    goal = Current.user.user_goal
    attrs = (params.permit(goal: %i[weight_goal_kg waist_goal_cm belly_goal_cm goal_mode steps_goal])[:goal] || {}).to_h.transform_values { _1.to_s.gsub(/[[:space:]]/, "").tr(",", ".").presence }
    if goal.update(attrs)
      Game::Hooks.bosses(Current.user)
      redirect_to measurements_path, notice: t("measurements.goals_saved"), status: :see_other
    else
      fields = goal.errors.attribute_names.map { |a| t("measurements.goal_fields.#{a}", default: a.to_s) }.join(", ")
      redirect_to measurements_path, alert: t("measurements.errors.goals_invalid", fields:), status: :see_other
    end
  end
end
