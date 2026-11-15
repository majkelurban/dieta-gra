module Studio
  # The creator's multi-day plans (an admin sees all).
  class PlansController < BaseController
    before_action :set_plan, only: %i[edit update destroy publish unpublish add_entry remove_entry]
    FIELDS = %i[name description days_count kcal_base].freeze

    def index
      @plans = scope.order(:name).to_a
    end

    def new
      @plan = CreatorPlan.new
    end

    def create
      result = ::CreatorPlans::Save.call(user: Current.user, **plan_params.to_h.symbolize_keys)
      if result.success?
        redirect_to edit_studio_plan_path(result.plan), status: :see_other, notice: t("studio.plans.created")
      else
        @plan = result.plan
        render :new, status: :unprocessable_content
      end
    end

    def edit
      load_edit
    end

    def update
      result = ::CreatorPlans::Save.call(user: Current.user, plan: @plan, **plan_params.to_h.symbolize_keys)
      return redirect_to(edit_studio_plan_path(@plan), status: :see_other, notice: t("studio.recipes.saved")) if result.success?

      load_edit
      render :edit, status: :unprocessable_content
    end

    def destroy
      @plan.destroy
      redirect_to studio_plans_path, status: :see_other, notice: t("studio.plans.deleted")
    end

    def publish
      result = ::CreatorPlans::SetVisibility.call(user: Current.user, plan: @plan, public: true)
      back(result.success? ? { notice: t("studio.plans.published") } : { alert: t("studio.plans.errors.#{result.error}") })
    end

    def unpublish
      ::CreatorPlans::SetVisibility.call(user: Current.user, plan: @plan, public: false)
      back(notice: t("studio.plans.unpublished"))
    end

    def add_entry
      result = ::CreatorPlans::AddEntry.call(user: Current.user, plan: @plan, recipe_id: params[:recipe_id], day_index: params[:day_index], meal_type: params[:meal_type])
      back(result.success? ? { notice: t("studio.plans.entry_added") } : { alert: t("studio.plans.errors.#{result.error}") })
    end

    def remove_entry
      @plan.entries.find_by(id: params[:entry_id])&.destroy
      back(notice: t("studio.plans.entry_removed"))
    end

    private

    def scope = Current.user.admin? ? CreatorPlan.all : Current.user.creator_plans

    def set_plan = @plan = scope.find(params[:id])

    def plan_params = params.expect(creator_plan: FIELDS)

    def back(opts) = redirect_to(edit_studio_plan_path(@plan), status: :see_other, **opts)

    def load_edit
      @entries_by_day = @plan.entries.includes(:recipe).group_by(&:day_index)
      @recipes = Recipe.visible_to(Current.user).order(:name).select(:id, :name, :meal_type, :visibility)
    end
  end
end
