module Pantry
  # Adds a product to the user's pantry. Pass `grams:` for normal products or `pieces:` for products
  # counted in pieces (eggs), never both; the unit is taken from the product. If the product is
  # already in the pantry the amount is added to the existing row (no duplicates). The product is
  # re-read through `Product.visible_to(user)`.
  #
  # Returns a Pantry::Result with `item`. Failures: missing user or product, invisible or deleted
  # product, wrong unit, bad amount (finite number above zero, at most 1,000,000), bad expiry date.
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

      quantity, error = Support.quantity_for(product, grams: @grams, pieces: @pieces)
      return Support.failure(item, :base, error) if error

      expires_on = parse_expiry
      return Support.failure(item, :expires_on, :invalid) if expires_on == :invalid

      add(product, quantity, expires_on)
    rescue ActiveRecord::InvalidForeignKey
      Support.failure(item, :base, :no_longer_exists)
    end

    private

    def add(product, quantity, expires_on)
      ActiveRecord::Base.transaction(requires_new: true) do
        item = PantryItem.lock.find_by(user_id: @user.id, product_id: product.id)
        item ||= PantryItem.new(user_id: @user.id, product:, unit: product.counted_in_pieces ? "piece" : "g", quantity: 0)
        item.quantity += quantity
        item.expires_on = expires_on if expires_on
        item.note = @note unless @note.nil?
        Result.new(item:, success: save(item))
      end
    rescue ActiveRecord::RecordNotUnique
      # Two first adds raced; retry once on the row the other request created.
      retry_once(product, quantity, expires_on)
    end

    def save(item)
      item.save
    end

    def retry_once(product, quantity, expires_on)
      return Support.failure(PantryItem.new, :product, :taken) if @retried

      @retried = true
      add(product, quantity, expires_on)
    end

    def parse_expiry
      return nil if @expires_on.nil?

      FoodLog::Entries.parse_date(@expires_on) || :invalid
    end
  end
end
