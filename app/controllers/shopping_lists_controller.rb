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
    @list = Current.user.shopping_lists.find(params[:id])
    @items = @list.items.includes(:product).where(bought: true).where.not(product_id: nil).to_a
  end

  def complete
    list = Current.user.shopping_lists.find(params[:id])
    entries = parse_entries
    return redirect_to finish_shopping_list_path(list), alert: t("shopping.errors.entry_invalid"), status: :see_other if entries.nil?

    result = Shopping::Finish.call(user: Current.user, list:, entries:)
    if result.success?
      redirect_to shopping_list_path(list), notice: t("shopping.finished"), status: :see_other
    else
      redirect_to finish_shopping_list_path(list), alert: t("shopping.errors.#{result.error}"), status: :see_other
    end
  end

  private

  # { item_id => { quantity:, expires_on: } }, or nil when any amount or date is junk.
  def parse_entries
    raw = params[:items]
    return {} unless raw.respond_to?(:to_unsafe_h)

    raw.to_unsafe_h.to_h do |id, f|
      q = f["quantity"].to_s.strip.tr(",", ".")
      quantity = q.empty? ? nil : (q.match?(/\A\d{1,6}(\.\d{1,2})?\z/) ? BigDecimal(q) : :bad)
      date = f["expires_on"].to_s.strip.empty? ? nil : (Date.iso8601(f["expires_on"].to_s) rescue :bad)
      return nil if quantity == :bad || date == :bad || quantity&.zero?

      [ id.to_s, { quantity:, expires_on: date } ]
    end
  end

  def skipped_notice(result)
    result.skipped.any? ? t("shopping.skipped", count: result.skipped.size) : t("shopping.ready")
  end
end
