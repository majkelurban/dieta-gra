module Products
  # Edits a GLOBAL product (macros, piece rules). Creator/admin only; the usda quality mark is admin only.
  # Errors: :not_allowed, :invalid.
  class Update
    ATTRIBUTES = %i[name kcal_100g protein_100g fat_100g carbs_100g fiber_100g density_g_ml grams_per_piece counted_in_pieces quality].freeze
    Result = Data.define(:product, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(actor:, product:, **attributes)
      @actor = actor
      @product = product
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return Result.new(@product, :not_allowed) unless @actor&.can_edit_catalog? && @product.global?
      return Result.new(@product, :not_allowed) if @attributes[:quality].to_s == "usda" && !@actor.admin?

      @product.assign_attributes(@attributes)
      @product.save ? Result.new(@product, nil) : Result.new(@product, :invalid)
    rescue ActiveRecord::RecordNotUnique
      @product.errors.add(:name, :taken)
      Result.new(@product, :invalid)
    end
  end
end
