module Products
  # Adds a global product copied from a private one (the private ones stay; merging is a later job). Needs the
  # creator/admin role. Errors: :not_allowed, :not_found, :not_candidate, :exists.
  class Promote
    COPIED = %i[category_id name kcal_100g protein_100g fat_100g carbs_100g fiber_100g density_g_ml grams_per_piece counted_in_pieces].freeze
    Result = Data.define(:product, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(actor:, source_id:)
      @actor = actor
      @source_id = source_id.to_s
    end

    def call
      return Result.new(nil, :not_allowed) unless @actor&.can_edit_catalog?

      source = Product.where.not(owner_user_id: nil).find_by(id: @source_id)
      return Result.new(nil, :not_found) if source.nil?
      return Result.new(nil, :not_candidate) unless Products::PromotionCandidates.call.any? { _1.name.downcase == source.name.downcase }
      return Result.new(nil, :exists) if Product.global.exists?([ "lower(name) = ?", source.name.downcase ])

      product = Product.new(source.slice(*COPIED).merge(owner_user_id: nil, quality: "estimate", source: "promoted"))
      product.save ? Result.new(product, nil) : Result.new(product, :exists)
    rescue ActiveRecord::RecordNotUnique
      Result.new(nil, :exists)
    end
  end
end
