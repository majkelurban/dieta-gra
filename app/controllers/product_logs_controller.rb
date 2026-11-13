# Logging a product (no recipe) as eaten: search or pick a recent one, choose an amount from
# ready-made portions (or type grams), save. Also removes such an entry from the food log.
# The work itself is FoodLog::LogProduct / FoodLog::RemoveEntry.
class ProductLogsController < ApplicationController
  before_action :load_context, only: %i[new create]

  def new
    if params[:product_id].present?
      load_product(params[:product_id])
    else
      @query = params[:q].to_s.squish.first(100)
      @recent = @query.empty? ? Products::Recent.call(user: Current.user) : []
      @products = Products::Search.call(user: Current.user, query: @query)
    end
  end

  def create
    load_product(params[:product_id])
    grams = chosen_grams
    return render_error(:invalid_grams) if grams.nil?

    if @date > FoodLog::Entries.today_for(Current.user)
      # A future day cannot be eaten yet: the amount goes to the plan.
      result = MealPlans::AddProductEntry.call(user: Current.user, product: @product, grams:, planned_on: @date, meal_type: @meal_type)
      notice = t("flash.product_logs.planned", name: @product.name)
    else
      result = FoodLog::LogProduct.call(user: Current.user, product: @product, grams:, meal_type: @meal_type, eaten_on: @date)
      notice = t("flash.product_logs.logged", name: @product.name)
    end
    if result.success?
      redirect_to root_path(date: @date), notice:, status: :see_other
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

  # Today or earlier is logged as eaten, a later day (within the plannable range) goes to the plan.
  # A bad date or meal type is a 404, not a silent fallback.
  def load_context
    today = FoodLog::Entries.today_for(Current.user)
    @date = params[:date].blank? ? today : FoodLog::Entries.parse_date(params[:date].to_s)
    @meal_type = params[:meal_type].to_s
    raise ActiveRecord::RecordNotFound if @date.nil? || !MealPlans::Support.plannable?(@date, today) || !Recipe::MEAL_TYPES.include?(@meal_type)
  end

  # One lookup, only among visible products; anything but a plain id (array, hash) is a 404.
  def load_product(id)
    raise ActiveRecord::RecordNotFound unless id.is_a?(String)

    @product = Product.visible_to(Current.user).includes(:category, :packages).find(id)
    @options = Products::PortionOptions.call(product: @product)
  end

  # The typed amount (in grams, or in pieces for a product counted in pieces) wins over a tile.
  def chosen_grams
    return parse_grams(params[:grams]) if params[:custom_grams].blank?
    return parse_grams(params[:custom_grams]) unless params[:custom_unit].to_s == "pcs"
    return unless @product.counted_in_pieces && @product.grams_per_piece

    pieces = parse_grams(params[:custom_grams])
    grams = pieces && (pieces * @product.grams_per_piece).round(2)
    grams if grams&.positive? && grams <= 100_000
  end

  # Grams as typed (comma or dot); anything that is not a plain positive number is refused.
  def parse_grams(raw)
    text = raw.to_s.strip.tr(",", ".")
    return unless text.match?(/\A\d{1,6}(\.\d{1,2})?\z/)

    value = BigDecimal(text)
    value if value.positive? && value <= 100_000
  end

  def render_error(key)
    flash.now[:alert] = t("product_logs.errors.#{key}")
    render :new, status: :unprocessable_content
  end
end
