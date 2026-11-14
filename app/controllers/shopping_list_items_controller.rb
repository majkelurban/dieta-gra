class ShoppingListItemsController < ApplicationController
  def create
    list = Current.user.shopping_lists.find(params[:shopping_list_id])
    raw = params[:quantity].to_s.strip.tr(",", ".")
    quantity = raw.match?(/\A\d{1,6}(\.\d{1,2})?\z/) ? BigDecimal(raw) : nil
    if raw.present? && (quantity.nil? || quantity.zero?)
      return redirect_to shopping_list_path(list), alert: t("shopping.errors.item_quantity_invalid"), status: :see_other
    end
    result = Shopping::AddItem.call(user: Current.user, list:, name: params[:name].to_s, quantity:)
    redirect_to shopping_list_path(list), status: :see_other,
                **(result.success? ? {} : { alert: t("shopping.errors.item_#{result.error}") })
  end

  def purchased
    list = Current.user.shopping_lists.find(params[:shopping_list_id])
    raw = params[:bought_quantity].to_s.strip.tr(",", ".")
    quantity = raw.match?(/\A\d{1,6}(\.\d{1,2})?\z/) ? BigDecimal(raw) : nil
    if raw.present? && (quantity.nil? || quantity.zero?)
      return redirect_to shopping_list_path(list), alert: t("shopping.errors.item_quantity_invalid"), status: :see_other
    end

    expires_on = params[:expires_on].presence && (Date.iso8601(params[:expires_on].to_s) rescue :bad)
    return redirect_to shopping_list_path(list), alert: t("pantry.errors.invalid_expiry", default: "Zła data"), status: :see_other if expires_on == :bad

    result = Shopping::SetPurchased.call(user: Current.user, item_id: list.items.find(params[:id]).id, quantity:, expires_on:)
    redirect_to shopping_list_path(list), status: :see_other, **(result.success? ? {} : { alert: t("shopping.errors.item_#{result.error}") })
  end

  def update
    list = Current.user.shopping_lists.find(params[:shopping_list_id])
    result = Shopping::ToggleBought.call(user: Current.user, item_id: list.items.find(params[:id]).id)
    raise ActiveRecord::RecordNotFound if result.error == :not_found

    redirect_to shopping_list_path(list), status: :see_other,
                **(result.success? ? {} : { alert: t("shopping.errors.item_#{result.error}") })
  end
end
