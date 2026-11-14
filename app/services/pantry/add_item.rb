module Pantry
  # Adds a product to the user's pantry. Pass `grams:` for normal products or `pieces:` for products
  # counted in pieces (eggs), never both, as numbers. A new row takes its unit from the product; an
  # existing row keeps its own unit. If the product is already in the pantry with the SAME expiry date
  # (or both have none) the amount is added to that batch; a different date makes a new batch. The product is re-read through `Product.visible_to(user)`.
  #
  # Returns a Pantry::Result with `item`. Failures: missing user or product, invisible or deleted
  # product, wrong unit, bad amount (finite number above zero), a total above 1,000,000, bad expiry.
  class AddItem
    def self.call(...) = new(...).call

    def initialize(user:, product:, grams: nil, pieces: nil, expires_on: nil, note: nil)
      @user = user
      @product = product
      @grams = grams
      @pieces = pieces
      @expires_on = expires_on
      @note = note
    end

    def call
      item = PantryItem.new
      return Support.failure(item, :user, :required) if @user.nil?
      return Support.failure(item, :product, :required) if @product.nil?

      product = Product.visible_to(@user).find_by(id: @product.id)
      return Support.failure(item, :base, :not_visible) if product.nil?

      expires_on = Support.parse_expiry(@expires_on)
      return Support.failure(item, :expires_on, :invalid) if expires_on == :invalid

      attempts = 0
      begin
        add(product, expires_on)
      rescue ActiveRecord::RecordNotUnique
        # Two first adds raced: the other request created the row, so the retry finds and updates it.
        attempts += 1
        retry if attempts < 2
        Support.failure(item, :product, :taken)
      end
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(item, :base, :no_longer_exists)
    end

    private

    def add(product, expires_on)
      ActiveRecord::Base.transaction(requires_new: true) do
        # The batch is the row with the same expiry date (no date = the undated batch); other batches keep their own dates.
        siblings = PantryItem.lock.where(user_id: @user.id, product_id: product.id).order(:id).to_a
        item = siblings.find { _1.expires_on == expires_on }
        unit = siblings.first&.unit || (product.counted_in_pieces ? "piece" : "g")
        item ||= PantryItem.new(user_id: @user.id, product:, unit:, quantity: 0)

        quantity, error = Support.quantity_for(item.unit, grams: @grams, pieces: @pieces)
        next Support.failure(item, :base, error) if error
        next Support.failure(item, :base, :too_much) if item.quantity + quantity > PantryItem::MAX_QUANTITY

        item.quantity += quantity
        item.expires_on = expires_on
        item.note = @note unless @note.nil?
        Result.new(item:, success: item.save)
      end
    end
  end
end
