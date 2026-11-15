module MealPlans
  # Lays a creator plan over the user's calendar starting on `from` (day 1 = from). Entries go in with
  # source "creator_plan", so they stay swappable like any other. A slot that already has an entry that day is
  # left alone and counted in `skipped` (nothing is replaced). All or nothing under the per-user lock.
  # Errors: :user_required, :plan_not_visible, :invalid_date, :apply_failed.
  class ApplyCreatorPlan
    Result = Data.define(:entries, :skipped, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, plan:, from:, share_stats: true)
      @user = user
      @share_stats = share_stats
      @plan = plan
      @from = from
    end

    def call
      return failure(:user_required) if @user.nil?

      plan = CreatorPlan.visible_to(@user).find_by(id: @plan&.id)
      return failure(:plan_not_visible) if plan.nil?

      from = FoodLog::Entries.parse_date(@from)
      today = FoodLog::Entries.today_for(@user)
      return failure(:invalid_date) if from.nil? || !Support.plannable?(from, today) || !Support.plannable?(from + (plan.days_count - 1), today)

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        Support.lock_user(@user)
        follow(plan, from) # first: it is what makes the plan-only recipes visible to this user
        result = run(plan, from)
        raise ActiveRecord::Rollback unless result.success?
      end
      result
    end

    private

    def run(plan, from)
      taken = MealPlanEntry.where(user_id: @user.id, planned_on: from...(from + plan.days_count), product_id: nil).pluck(:planned_on, :meal_type).to_set
      entries = []
      skipped = 0
      plan.entries.includes(:recipe).each do |e|
        date = from + (e.day_index - 1)
        if taken.include?([ date, e.meal_type ]) && e.meal_type != "snack"
          skipped += 1
          next
        end
        res = AddEntry.call(user: @user, recipe: e.recipe, planned_on: date, meal_type: e.meal_type, source: "creator_plan")
        return Result.new([], skipped, :apply_failed) unless res.success?

        entries << res.entry
      end
      Result.new(entries, skipped, nil)
    end

    def follow(plan, from)
      f = CreatorPlanFollowing.find_or_initialize_by(user: @user, creator_plan: plan)
      f.share_stats = @share_stats if f.new_record? # an existing choice is changed only through "sharing"
      f.started_on = from
      f.save!
    end

    def failure(error) = Result.new([], 0, error)
  end
end
