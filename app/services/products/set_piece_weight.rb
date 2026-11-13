module Products
  # Saves the weight of one piece (e.g. one egg) so a product can be counted in pieces.
  # - Private product, its owner: the product itself gets the weight and becomes counted in pieces.
  # - Global product, any user: the weight is stored as that user's suggestion (one per user and
  #   product, a repeat overwrites it). It applies to that user only, until moderated in Studio.
  # Returns a Result with `product`, `suggestion` (global case only) and `success?`. Someone else's
  # private product, a missing user or product, and an invalid weight give a failed Result.
  class SetPieceWeight
    Result = Data.define(:product, :suggestion, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, product:, grams_per_piece:)
      @user = user
      @product = product
      @grams = grams_per_piece
    end

    def call
      return failure(:product, :blank) if @product.nil?
      return failure(:base, :not_allowed) if @user.nil?
      return save_on_product if @product.owner_user_id == @user.id
      return failure(:base, :not_allowed) unless @product.global?

      save_suggestion
    rescue ActiveRecord::RecordNotUnique
      save_suggestion
    rescue ActiveRecord::InvalidForeignKey
      failure(:product, :blank)
    end

    private

    def save_on_product
      @product.assign_attributes(grams_per_piece: @grams, counted_in_pieces: true)
      saved = ActiveRecord::Base.transaction(requires_new: true) { @product.save }
      Result.new(product: @product, suggestion: nil, success: saved)
    end

    def save_suggestion
      suggestion = ProductPieceSuggestion.find_or_initialize_by(user_id: @user.id, product_id: @product.id)
      suggestion.grams = @grams
      saved = ActiveRecord::Base.transaction(requires_new: true) { suggestion.save }
      Result.new(product: @product, suggestion:, success: saved)
    end

    def failure(attribute, error)
      @product&.errors&.add(attribute, error)
      Result.new(product: @product, suggestion: nil, success: false)
    end
  end
end
