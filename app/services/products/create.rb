module Products
  # Creates a product. By default it is private to `user`. Global (shared catalog)
  # products can only be created by an admin. Only catalog attributes are accepted,
  # so ownership cannot be set through params.
  class Create
    ATTRIBUTES = %i[name kcal_100g protein_100g fat_100g carbs_100g fiber_100g
                    density_g_ml grams_per_piece source quality].freeze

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
      if @global && !@user.admin?
        product.errors.add(:base, :not_allowed)
        return Result.new(product:, success: false)
      end

      Result.new(product:, success: product.save)
    rescue ActiveRecord::RecordNotUnique
      product.errors.add(:name, :taken)
      Result.new(product:, success: false)
    end
  end
end
