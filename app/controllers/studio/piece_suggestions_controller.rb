module Studio
  class PieceSuggestionsController < BaseController
    def index
      @suggestions = ProductPieceSuggestion.includes(:product).order(:product_id, :created_at).limit(LIST_LIMIT).to_a.group_by(&:product)
    end

    def update
      ::Products::ReviewPieceSuggestion.call(actor: Current.user, suggestion: ProductPieceSuggestion.find(params[:id]), accept: true)
      redirect_to studio_piece_suggestions_path, status: :see_other, notice: t("studio.products.accepted")
    end

    def destroy
      ::Products::ReviewPieceSuggestion.call(actor: Current.user, suggestion: ProductPieceSuggestion.find(params[:id]), accept: false)
      redirect_to studio_piece_suggestions_path, status: :see_other, notice: t("studio.products.dismissed")
    end
  end
end
