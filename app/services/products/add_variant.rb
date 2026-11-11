module Products
  # Adds a brand variant (label data) to a product the user can see. By default the variant is
  # private to `user`; a global variant (shared catalog) can only be added by a creator or an admin. Only
  # variant attributes are accepted (symbol keys), so ownership cannot be set through params.
  #
  # Returns a Result with `variant` and `success?`. A missing user or product, a product the user
  # cannot see, a global variant on a private product, a refused global variant, validation failures, a duplicate (brand + name, or EAN,
  # even under a race) and a product deleted in the meantime give a failed Result. The save uses
  # a savepoint, so the service is safe to call inside a larger transaction.
  class AddVariant
    ATTRIBUTES = %i[brand name ean kcal_100g protein_100g fat_100g carbs_100g fiber_100g
                    sugars_100g saturated_fat_100g salt_100g quality].freeze

    Result = Data.define(:variant, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, product:, global: false, **attributes)
      @user = user
      @product = product
      @global = global
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      variant = ProductVariant.new(@attributes)
      return failure(variant, :base, :required) if @user.nil?
      return failure(variant, :product, :blank) if @product.nil?

      product = Product.visible_to(@user).find_by(id: @product.id)
      return failure(variant, :product, :blank) if product.nil?

      variant.assign_attributes(product_id: product.id, owner_user_id: (@global ? nil : @user.id))
      return failure(variant, :base, :not_allowed) if @global && !@user.can_edit_catalog?
      return failure(variant, :base, :global_on_private) if @global && !product.global?

      saved = ActiveRecord::Base.transaction(requires_new: true) { variant.save }
      Result.new(variant:, success: saved)
    rescue ActiveRecord::RecordNotUnique => e
      e.message.include?("ean") ? failure(variant, :ean, :taken) : failure(variant, :brand, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(variant, :product, :blank)
    end

    private

    def failure(variant, attribute, error)
      variant.errors.add(attribute, error)
      Result.new(variant:, success: false)
    end
  end
end
