# Logging a product (no recipe) as eaten: search or pick a recent one, choose an amount from
# ready-made portions (or type grams), save. Also removes such an entry from the food log.
# The work itself is FoodLog::LogProduct / FoodLog::RemoveEntry.
class ProductLogsController < ApplicationController
  before_action :load_context, only: %i[new create]

  def new
    if params[:product_id].present?
      load_product(visible_products.find(params[:product_id]))
    else
      @query = params[:q].to_s.squish.first(100)
      @recent = @query.empty? ? Products::Recent.call(user: Current.user) : []
      @products = Products::Search.call(user: Current.user, query: @query)
    end
  end

  def create
    load_product(visible_products.find(params[:product_id]))
    grams = parse_grams(params[:custom_grams].presence || params[:grams])
    return render_error(:invalid_grams) if grams.nil?

    result = FoodLog::LogProduct.call(user: Current.user, product: @product, grams:, meal_type: @meal_type, eaten_on: @date)
    if result.success?
      redirect_to root_path(date: @date), notice: t("flash.product_logs.logged", name: @product.name), status: :see_other
    else
      render_error(:log_failed)
    end
  end

  def destroy
    entry = Current.user.food_log_entries.find(params[:id])
    result = FoodLog::RemoveEntry.call(user: Current.user, entry:)
    back = root_path(date: FoodLog::Entries.parse_date(params[:date].to_s) || entry.eaten_on)
    if result.success?
      redirect_to back, notice: t("flash.product_logs.removed"), status: :see_other
    else
      alert = result.entry.errors.of_kind?(:base, :linked_to_plan) ? "flash.product_logs.linked" : "flash.product_logs.remove_failed"
      redirect_to back, alert: t(alert), status: :see_other
    end
  end

  private

  # Eaten food only: today or earlier. A bad date or meal type is a 404, not a silent fallback.
  def load_context
    today = FoodLog::Entries.today_for(Current.user)
    @date = params[:date].blank? ? today : FoodLog::Entries.parse_date(params[:date].to_s)
    @meal_type = params[:meal_type].to_s
    raise ActiveRecord::RecordNotFound if @date.nil? || @date > today || !Recipe::MEAL_TYPES.include?(@meal_type)
  end

  def visible_products = Product.visible_to(Current.user)

  def load_product(product)
    @product = Product.includes(:category, :packages).find(product.id)
    @options = Products::PortionOptions.call(product: @product)
  end

  # Grams as typed (comma or dot); anything that is not a plain positive number is refused.
  def parse_grams(raw)
    value = BigDecimal(raw.to_s.strip.tr(",", "."), exception: false)
    value if value&.finite? && value.positive? && value <= 100_000
  end

  def render_error(key)
    flash.now[:alert] = t("product_logs.errors.#{key}")
    render :new, status: :unprocessable_content
  end
end
