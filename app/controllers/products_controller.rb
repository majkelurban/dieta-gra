# A new private product made by the user while logging food. Shared catalog moderation is Studio's job.
class ProductsController < ApplicationController
  FIELDS = %i[name kcal_100g protein_100g fat_100g carbs_100g fiber_100g grams_per_piece].freeze

  before_action :load_context

  def new
    @product = Product.new
  end

  def create
    category = ProductCategory.find_by(id: product_params[:category_id].to_s)
    return render_form(Product.new(attributes).tap { _1.errors.add(:category, :blank) }) if category.nil?

    result = Products::Create.call(user: Current.user, category:, counted_in_pieces: attributes[:grams_per_piece].present?, **attributes)
    if result.success?
      redirect_to new_product_log_path(product_id: result.product.id, date: @date.iso8601, meal_type: @meal_type), status: :see_other
    else
      render_form(result.product)
    end
  end

  private

  def load_context
    today = FoodLog::Entries.today_for(Current.user)
    @date = params[:date].blank? ? today : FoodLog::Entries.parse_date(params[:date].to_s)
    @meal_type = params[:meal_type].to_s
    raise ActiveRecord::RecordNotFound if @date.nil? || !MealPlans::Support.plannable?(@date, today) || !Recipe::MEAL_TYPES.include?(@meal_type)
    @categories = ProductCategory.order(:position, :name)
  end

  # Permitted fields only, as a symbol-keyed hash; "3,5" counts as 3.5 and blank fields are left out.
  def attributes
    return @attributes if @attributes

    raw = product_params
    @attributes = FIELDS.filter_map { |f| [ f, raw[f].to_s.strip.tr(",", ".") ] unless raw[f].to_s.strip.empty? }.to_h
  end

  # A malformed `product` (not a hash) is a 400 from `expect`.
  def product_params = @product_params ||= params.expect(product: [ *FIELDS, :category_id ])

  def render_form(product)
    @product = product
    render :new, status: :unprocessable_content
  end
end
