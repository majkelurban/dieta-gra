module Products
  # Adds a NEW global product together with its first global variant, in one transaction.
  # For creators and admins: a creator can never add a bare global product, only one with a
  # variant (label data). If the product already exists, use Products::AddVariant instead.
  # The `usda` quality of the product can only be set by an admin.
  #
  # `product:` and `variant:` are attribute hashes (symbol keys, whitelisted like Products::Create
  # and Products::AddVariant). Returns a Result with `product`, `variant` and `success?`; any
  # failure rolls everything back and leaves nothing saved. Variant problems are on
  # `variant.errors`; `product.errors[:base]` then says `variant_invalid`.
  class CreateWithVariant
    Result = Data.define(:product, :variant, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, category:, product:, variant:)
      @user = user
      @category = category
      @product_attributes = product.to_h.slice(*Create::ATTRIBUTES)
      @variant_attributes = variant.to_h.slice(*AddVariant::ATTRIBUTES)
    end

    def call
      new_product = Product.new(@product_attributes.merge(category: @category))
      new_variant = ProductVariant.new(@variant_attributes)
      return failure(new_product, new_variant, :base, :required) if @user.nil?
      return failure(new_product, new_variant, :base, :not_allowed) unless @user.can_edit_catalog?
      return failure(new_product, new_variant, :quality, :not_allowed) if new_product.quality == "usda" && !@user.admin?

      saved = ActiveRecord::Base.transaction(requires_new: true) do
        ok = new_product.save
        if ok
          new_variant.assign_attributes(product: new_product, owner_user_id: nil)
          ok = new_variant.save
          new_product.errors.add(:base, :variant_invalid) unless ok
        end
        raise ActiveRecord::Rollback unless ok

        true
      end
      Result.new(product: new_product, variant: new_variant, success: saved == true)
    rescue ActiveRecord::RecordNotUnique => e
      if e.message.include?("product_variants")
        new_variant.errors.add(e.message.include?("ean") ? :ean : :brand, :taken)
        failure(new_product, new_variant, :base, :variant_invalid)
      else
        failure(new_product, new_variant, :name, :taken)
      end
    rescue ActiveRecord::InvalidForeignKey
      failure(new_product, new_variant, :category, :blank)
    end

    private

    def failure(product, variant, attribute, error)
      product.errors.add(attribute, error)
      Result.new(product:, variant:, success: false)
    end
  end
end
