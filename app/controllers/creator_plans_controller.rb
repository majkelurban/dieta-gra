# What a user sees: public plans from creators, with a button to lay one over the calendar.
class CreatorPlansController < ApplicationController
  def index
    @plans = CreatorPlan.public_plans.includes(:author).order(:name).limit(100).to_a
  end

  def show
    @plan = CreatorPlan.visible_to(Current.user).find(params[:id])
    @entries_by_day = @plan.entries.includes(:recipe).group_by(&:day_index)
    @today = FoodLog::Entries.today_for(Current.user)
    @following = CreatorPlanFollowing.find_by(user: Current.user, creator_plan: @plan)
  end

  def sharing
    plan = CreatorPlan.visible_to(Current.user).find(params[:id])
    f = CreatorPlanFollowing.find_by(user: Current.user, creator_plan: plan)
    f&.update!(share_stats: params[:share_stats] == "1")
    if f
      CreatorPlanStat.where(creator_plan_id: plan.id).delete_all unless f.share_stats # history may include this person
      Studio::PlanStats::Build.call(plan:, day: Date.current)
    end
    redirect_to creator_plan_path(plan), status: :see_other, notice: t("creator_plans.sharing_saved")
  end

  def apply
    plan = CreatorPlan.visible_to(Current.user).find(params[:id])
    result = MealPlans::ApplyCreatorPlan.call(user: Current.user, plan:, from: params[:from], share_stats: params[:share_stats] == "1")
    if result.success?
      redirect_to root_path(date: params[:from]), status: :see_other, notice: t("creator_plans.applied", count: result.entries.size, skipped: result.skipped)
    else
      redirect_to creator_plan_path(plan), status: :see_other, alert: t("creator_plans.errors.#{result.error}")
    end
  end
end
