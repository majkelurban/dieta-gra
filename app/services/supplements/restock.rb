module Supplements
  # Adds bought units to the stock (starts tracking when it was not tracked). `quantity` > 0.
  # Errors: :user_required, :not_found, :invalid.
  class Restock
    def self.call(...) = new(...).call

    def initialize(user:, supplement:, quantity:)
      @user = user
      @supplement = supplement
      @quantity = quantity
    end

    def call
      return Result.new(supplement: nil, error: :user_required) if @user.nil?

      record = @user.supplements.active.find_by(id: @supplement&.id)
      return Result.new(supplement: nil, error: :not_found) if record.nil?

      amount = BigDecimal(@quantity.to_s.strip.tr(",", "."), exception: false)
      return Result.new(supplement: record, error: :invalid) if amount.nil? || !amount.finite? || amount <= 0 || amount > 100_000

      record.with_lock do
        record.stock = (record.stock || 0) + amount
        record.save ? Result.new(supplement: record, error: nil) : Result.new(supplement: record, error: :invalid)
      end
    end
  end
end
