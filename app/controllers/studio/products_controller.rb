module Studio
  # Moderation of the global catalogue: promotion candidates, search/edit of global products.
  class ProductsController < BaseController
    FIELDS = %i[name kcal_100g protein_100g fat_100g carbs_100g fiber_100g density_g_ml grams_per_piece counted_in_pieces quality].freeze

    def index
      @query = params[:q].to_s.squish.first(100)
      @candidates = ::Products::PromotionCandidates.call
      @suggestions_count = ProductPieceSuggestion.count
      scope = Product.global.order(:name).limit(50)
      scope = scope.where("name ILIKE ?", "%#{Product.sanitize_sql_like(@query)}%") if @query.present?
      @products = scope
    end

    def edit
      @product = Product.global.find(params[:id])
    end

    def update
      @product = Product.global.find(params[:id])
      result = ::Products::Update.call(actor: Current.user, product: @product, **product_params.to_h.symbolize_keys)
      if result.success?
        redirect_to studio_products_path, status: :see_other, notice: t("studio.products.saved")
      elsif result.error == :not_allowed
        head :forbidden
      else
        render :edit, status: :unprocessable_content
      end
    end

    def promote
      result = ::Products::Promote.call(actor: Current.user, source_id: params[:source_id])
      redirect_to studio_products_path, status: :see_other,
                  **(result.success? ? { notice: t("studio.products.promoted") } : { alert: t("studio.products.errors.#{result.error}") })
    end

    private

    def product_params = params.expect(product: FIELDS)
  end
end
