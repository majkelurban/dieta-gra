module Products
  # A user proposes the weight of one piece of a GLOBAL product (private products are theirs to edit). One suggestion per
  # user and product; a new one replaces the old. Returns the suggestion, or nil when refused.
  class SuggestPieceWeight
    def self.call(user:, product:, grams:)
      return nil if user.nil? || product.nil? || !product.global?

      value = grams.to_s.strip.tr(",", ".")
      return nil unless value.match?(/\A\d{1,5}(\.\d{1,2})?\z/)

      s = ProductPieceSuggestion.find_or_initialize_by(user:, product:)
      s.grams = value
      s.save ? s : nil
    rescue ActiveRecord::RecordNotUnique
      retry
    end
  end
end
