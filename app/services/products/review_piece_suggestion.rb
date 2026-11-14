module Products
  # Accept (sets grams_per_piece of the global product and drops that product's suggestions) or dismiss one suggestion.
  class ReviewPieceSuggestion
    def self.call(actor:, suggestion:, accept:)
      return :not_allowed unless actor&.can_edit_catalog?

      if accept
        ProductPieceSuggestion.transaction do
          suggestion.product.update!(grams_per_piece: suggestion.grams)
          ProductPieceSuggestion.where(product_id: suggestion.product_id).delete_all
        end
        :accepted
      else
        suggestion.destroy
        :dismissed
      end
    end
  end
end
