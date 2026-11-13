module Products
  # The piece weight to use for `user`: the product's own, else the user's suggestion for a global
  # product. nil when the product cannot be counted in pieces for this user.
  class PieceWeight
    def self.call(...) = new(...).call

    def initialize(user:, product:)
      @user = user
      @product = product
    end

    def call
      return if @product.nil?
      return @product.grams_per_piece if @product.counted_in_pieces && @product.grams_per_piece

      ProductPieceSuggestion.find_by(user_id: @user.id, product_id: @product.id)&.grams if @user
    end
  end
end
