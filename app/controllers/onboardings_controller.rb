# Start survey shown once after the first sign-in. Work is done by Users::Onboard.
class OnboardingsController < ApplicationController
  skip_before_action :require_onboarding
  before_action :redirect_if_done

  FIELDS = (%i[weight_kg height_cm birth_year sex goal_mode weight_goal_kg steps_goal calorie_goal] + BodyMeasurement::CIRCUMFERENCES).freeze

  def show
    @goal = Current.user.user_goal || Current.user.build_user_goal
  end

  def update
    permitted = params.permit(*FIELDS, training_days: [])
    result = Users::Onboard.call(user: Current.user, params: permitted)
    if result.success?
      redirect_to root_path, notice: t("onboarding.done"), status: :see_other
    else
      names = result.fields.map { t("onboarding.fields.#{_1}", default: _1.to_s) }.join(", ")
      flash.now[:alert] = t("onboarding.errors.#{result.error}", fields: names)
      @goal = Current.user.user_goal || Current.user.build_user_goal
      @values = permitted.to_h
      render :show, status: :unprocessable_content
    end
  end

  private

  def redirect_if_done
    redirect_to root_path if Current.user.onboarded?
  end
end
