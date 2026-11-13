# "Don't know the weight of one piece?" on the amount screen: one field, saved through
# Products::SetPieceWeight, then back to the amount screen with piece tiles.
class ProductPieceWeightsController < ApplicationController
  before_action :load_context

  def new; end

  def create
    grams = parse_grams(params[:grams_per_piece])
    return render_error(:invalid) if grams.nil?

    result = Products::SetPieceWeight.call(user: Current.user, product: @product, grams_per_piece: grams)
    if result.success?
      redirect_to new_product_log_path(product_id: @product.id, date: @date.iso8601, meal_type: @meal_type), status: :see_other
    else
      render_error(:failed)
    end
  end

  private

  def load_context
    today = FoodLog::Entries.today_for(Current.user)
    @date = params[:date].blank? ? today : FoodLog::Entries.parse_date(params[:date].to_s)
    @meal_type = params[:meal_type].to_s
    raise ActiveRecord::RecordNotFound if @date.nil? || !MealPlans::Support.plannable?(@date, today) || !Recipe::MEAL_TYPES.include?(@meal_type)
    raise ActiveRecord::RecordNotFound unless params[:product_id].is_a?(String)

    @product = Product.visible_to(Current.user).find(params[:product_id])
  end

  # Plain positive number, comma or dot, up to 10 000 g.
  def parse_grams(raw)
    text = raw.to_s.strip.tr(",", ".")
    return unless text.match?(/\A\d{1,5}(\.\d{1,2})?\z/)

    value = BigDecimal(text)
    value if value.positive? && value <= 10_000
  end

  def render_error(key)
    flash.now[:alert] = t("piece_weights.errors.#{key}")
    render :new, status: :unprocessable_content
  end
end
