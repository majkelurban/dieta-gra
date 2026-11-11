module Pantry
  # Sets the quantity of a pantry row owned by `user` (a stock-take). `grams:` or `pieces:` as in
  # AddItem (read against the row's own unit), zero is allowed (the row stays, empty). Optionally
  # updates expiry and note; `clear_expiry: true` removes the expiry date. The unit never changes.
  # Authorization is by owner only: the owner can always stock-take a row, even if the product
  # became invisible to them.
  class SetQuantity
    def self.call(...) = new(...).call

    def initialize(user:, item:, grams: nil, pieces: nil, expires_on: nil, clear_expiry: false, note: nil)
      @user = user
      @item = item
      @grams = grams
      @pieces = pieces
      @expires_on = expires_on
      @clear_expiry = clear_expiry
      @note = note
    end

    def call
      Support.with_locked_item(@user, @item) do |found|
        quantity, error = Support.quantity_for(found.unit, grams: @grams, pieces: @pieces, allow_zero: true)
        next Support.failure(found, :base, error) if error

        expires_on = Support.parse_expiry(@expires_on)
        next Support.failure(found, :expires_on, :invalid) if expires_on == :invalid

        found.quantity = quantity
        found.expires_on = nil if @clear_expiry
        found.expires_on = expires_on if expires_on
        found.note = @note unless @note.nil?
        Result.new(item: found, success: found.save)
      end
    end
  end
end
