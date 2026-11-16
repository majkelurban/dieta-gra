# A user proposes the weight of one piece of a global product; creators review it in the Studio.
class ProductPieceSuggestionsController < ApplicationController
  def create
    product = Product.global.find(params[:product_id])
    ok = Products::SuggestPieceWeight.call(user: Current.user, product:, grams: params[:piece_grams])
    redirect_to new_product_log_path(product_id: product.id, date: params[:date], meal_type: params[:meal_type]),
                status: :see_other, **(ok ? { notice: t("product_logs.piece_suggested") } : { alert: t("product_logs.piece_invalid") })
  end
end
