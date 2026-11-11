module Products
  # Creates a product. By default it is private to `user`. Global (shared catalog)
  # products and the `usda` quality mark can only be set by an admin. Only catalog
  # attributes are accepted (symbol keys), so ownership cannot be set through params.
  # Unknown keys are ignored on purpose; controllers should pass permitted params as a symbolized hash.
  #
  # Returns a Result. Validation failures, a duplicate name (even under a race) and a
  # category deleted in the meantime give a failed Result with errors on `product`.
  class Create
    ATTRIBUTES = %i[name kcal_100g protein_100g fat_100g carbs_100g fiber_100g
                    density_g_ml grams_per_piece counted_in_pieces source quality].freeze

    Result = Data.define(:product, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, category:, global: false, **attributes)
      @user = user
      @category = category
      @global = global
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      product = Product.new(@attributes.merge(category: @category, owner_user: (@global ? nil : @user)))
      return failure(product, :base, :not_allowed) if @global && !@user.admin?
      return failure(product, :quality, :not_allowed) if product.quality == "usda" && !@user.admin?

      Result.new(product:, success: product.save)
    rescue ActiveRecord::RecordNotUnique
      failure(product, :name, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(product, :category, :blank)
    end

    private

    def failure(product, attribute, error)
      product.errors.add(attribute, error)
      Result.new(product:, success: false)
    end
  end
end
