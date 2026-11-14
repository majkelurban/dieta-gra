# Height, birth year and sex used for the burned-kcal estimate (Energy::DailyBurn).
class BodyProfilesController < ApplicationController
  def update
    goal = Current.user.user_goal || Current.user.build_user_goal
    attrs = params.permit(:height_cm, :birth_year, :sex).to_h.transform_values { _1.to_s.strip.presence }
    attrs["sex"] ||= "unspecified"
    if goal.update(attrs)
      redirect_to profile_path, notice: t("body_profile.saved"), status: :see_other
    else
      redirect_to profile_path, alert: t("body_profile.invalid"), status: :see_other
    end
  end
end
