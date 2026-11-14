# Shopping lists made from the plan. Work is done by Shopping:: services; this only parses params.
class ShoppingListsController < ApplicationController
  def index
    @lists = Current.user.shopping_lists.includes(:items).order(created_at: :desc).limit(50)
    @from = FoodLog::Entries.parse_date(params[:from]) || FoodLog::Entries.today_for(Current.user)
    @to = FoodLog::Entries.parse_date(params[:to]) || @from + 6
  end

  def show
    @list = Current.user.shopping_lists.find(params[:id])
    @items = @list.items.includes(product: :category, sources: { meal_plan_entry: %i[product recipe] }).to_a
    @groups = @items.group_by { _1.product&.category&.name || t("shopping.other") }
  end

  def create
    from = FoodLog::Entries.parse_date(params[:from])
    to = FoodLog::Entries.parse_date(params[:to])
    result = Shopping::Generate.call(user: Current.user, from:, to:)
    if result.success?
      redirect_to shopping_list_path(result.list), notice: skipped_notice(result), status: :see_other
    else
      redirect_to shopping_lists_path(from: params[:from].to_s.first(10), to: params[:to].to_s.first(10)),
                  alert: t("shopping.errors.#{result.error}"), status: :see_other
    end
  end

  def destroy
    list = Current.user.shopping_lists.find(params[:id])
    list.destroy!
    redirect_to shopping_lists_path, notice: t("shopping.deleted", name: list.name), status: :see_other
  end

  def regenerate
    list = Current.user.shopping_lists.find(params[:id])
    result = Shopping::Regenerate.call(user: Current.user, list:)
    redirect_to shopping_list_path(list), status: :see_other,
                **(result.success? ? { notice: skipped_notice(result) } : { alert: t("shopping.errors.#{result.error}") })
  end

  def finish
    list = Current.user.shopping_lists.find(params[:id])
    result = Shopping::Finish.call(user: Current.user, list:)
    redirect_to shopping_list_path(list), status: :see_other,
                **(result.success? ? { notice: t("shopping.finished", count: result.added) } : { alert: t("shopping.errors.#{result.error}") })
  end

  private

  def skipped_notice(result)
    result.skipped.any? ? t("shopping.skipped", count: result.skipped.size) : t("shopping.ready")
  end
end
