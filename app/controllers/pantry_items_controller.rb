# The pantry screen: what is at home, with expiry colours and what the plan reserves. Add a product
# (search, amount, expiry), change the amount with +/-, remove a row. The work is done by Pantry:: services.
class PantryItemsController < ApplicationController
  STEP = BigDecimal("100") # grams per +/- tap; 1 piece for rows counted in pieces

  def index
    @overview = Pantry::Overview.call(user: Current.user)
    @query = params[:q].to_s.squish.first(100)
    @categories = @overview.rows.map { _1.item.product.category }.uniq.sort_by { _1.name.to_s.downcase }
    @category = @categories.find { _1.id.to_s == params[:category].to_s }
    @rows = @overview.rows.select do |row|
      product = row.item.product
      (@category.nil? || product.category_id == @category.id) && (@query.empty? || product.name.downcase.include?(@query.downcase))
    end
    @groups = @rows.group_by { _1.item.product_id }.values
  end

  def new
    if params[:product_id].present?
      load_product(params[:product_id])
    else
      @query = params[:q].to_s.squish.first(100)
      @products = Products::Search.call(user: Current.user, query: @query)
    end
  end

  def create
    load_product(params[:product_id])
    amount = parse_amount(params[:amount])
    return render_error(:invalid_amount) if amount.nil?

    result = Pantry::AddItem.call(user: Current.user, product: @product, expires_on: params[:expires_on].to_s,
                                  **(@product.counted_in_pieces ? { pieces: amount } : { grams: amount }))
    if result.success?
      redirect_to pantry_items_path, notice: t("flash.pantry.added", name: @product.name), status: :see_other
    else
      render_error(result.item.errors.of_kind?(:expires_on, :invalid) ? :invalid_expiry : :add_failed)
    end
  end

  # +/- on the amount: params[:direction] is "up" or "down" (one step; never below zero).
  def update
    direction = params[:direction].to_s
    return head :unprocessable_content unless %w[up down].include?(direction)

    item = Current.user.pantry_items.find(params[:id])
    result = nil
    # The row is locked while the new amount is worked out, so two quick taps add up instead of overwriting each other.
    ActiveRecord::Base.transaction do
      item.lock!
      step = item.pieces? ? BigDecimal("1") : STEP
      quantity = direction == "up" ? item.quantity + step : [ item.quantity - step, 0 ].max
      result = Pantry::SetQuantity.call(user: Current.user, item:, **(item.pieces? ? { pieces: quantity } : { grams: quantity }))
    end
    redirect_to pantry_items_path, status: :see_other, **(result.success? ? {} : { alert: t("flash.pantry.update_failed") })
  end

  def destroy
    item = Current.user.pantry_items.find(params[:id])
    result = Pantry::RemoveItem.call(user: Current.user, item:)
    redirect_to pantry_items_path, status: :see_other,
                **(result.success? ? { notice: t("flash.pantry.removed") } : { alert: t("flash.pantry.remove_failed") })
  end

  # Sets or clears the expiry date of one batch (merges into the batch with the same date if there is one).
  def expiry
    item = Current.user.pantry_items.find(params[:id])
    result = Pantry::SetExpiry.call(user: Current.user, item:, expires_on: params[:expires_on].to_s)
    redirect_to pantry_items_path, status: :see_other, **(result.success? ? { notice: t("pantry.expiry_saved") } : { alert: t("flash.pantry.update_failed") })
  end

  # "Dopisz do zakupów": puts the product on the chosen open shopping list (param list_id), else the newest.
  def shop
    item = Current.user.pantry_items.includes(:product).find(params[:id])
    lists = Current.user.shopping_lists.where(status: "open")
    list = params[:list_id].present? ? lists.find(params[:list_id].to_s) : lists.order(created_at: :desc).first
    return redirect_back_or_to(plan_path, alert: t("pantry.no_open_list"), status: :see_other) if list.nil?

    result = Shopping::AddItem.call(user: Current.user, list:, name: item.product.name, unit: item.unit)
    redirect_back_or_to(plan_path, status: :see_other,
                        **(result.success? ? { notice: t("pantry.shopped", name: item.product.name, list: list.name) } : { alert: t("pantry.shop_failed") }))
  end

  private

  def load_product(id)
    raise ActiveRecord::RecordNotFound unless id.is_a?(String)

    @product = Product.visible_to(Current.user).includes(:category).find(id)
  end

  def parse_amount(raw)
    text = raw.to_s.strip.tr(",", ".")
    return unless text.match?(/\A\d{1,6}(\.\d{1,2})?\z/)

    value = BigDecimal(text)
    value if value.positive? && value <= PantryItem::MAX_QUANTITY
  end

  def render_error(key)
    flash.now[:alert] = t("pantry.errors.#{key}")
    render :new, status: :unprocessable_content
  end
end
