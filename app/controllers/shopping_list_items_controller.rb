class ShoppingListItemsController < ApplicationController
  def create
    list = Current.user.shopping_lists.find(params[:shopping_list_id])
    raw = params[:quantity].to_s.strip.tr(",", ".")
    quantity = raw.match?(/\A\d{1,6}(\.\d{1,2})?\z/) ? BigDecimal(raw) : nil
    result = Shopping::AddItem.call(user: Current.user, list:, name: params[:name].to_s, quantity:)
    redirect_to shopping_list_path(list), status: :see_other,
                **(result.success? ? {} : { alert: t("shopping.errors.item_#{result.error}") })
  end

  def update
    result = Shopping::ToggleBought.call(user: Current.user, item_id: params[:id].to_s)
    raise ActiveRecord::RecordNotFound if result.error == :not_found

    redirect_to shopping_list_path(params[:shopping_list_id]), status: :see_other,
                **(result.success? ? {} : { alert: t("shopping.errors.item_#{result.error}") })
  end
end
