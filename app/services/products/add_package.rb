module Products
  # Adds a package (e.g. "cottage cheese 200 g", "eggs x10") to a product.
  # Allowed for the owner of a private product, or for an admin on any product.
  # Only package attributes are accepted (symbol keys); unknown keys are ignored.
  #
  # The package is built detached (by product_id), so a refused or invalid package
  # never shows up in `product.packages` in memory.
  #
  # Returns a Result with `package` and `success?`. Refusals (including a missing user),
  # a missing product, validation failures, a duplicate name (even under a race) and a
  # product deleted in the meantime give a failed Result. The save uses a savepoint, so
  # the service is safe to call inside a larger transaction.
  class AddPackage
    ATTRIBUTES = %i[name grams pieces store].freeze

    Result = Data.define(:package, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, product:, variant: nil, **attributes)
      @user = user
      @product = product
      @variant = variant
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return failure(ProductPackage.new(@attributes), :product, :blank) if @product.nil?

      package = ProductPackage.new(@attributes.merge(product_id: @product.id))
      variant = nil
      if @variant
        variant = ProductVariant.visible_to(@user).find_by(id: @variant.id, product_id: @product.id) if @user
        return failure(package, :variant, :blank) if variant.nil?

        package.variant_id = variant.id
      end
      return failure(package, :base, :not_allowed) unless allowed?(variant)

      saved = ActiveRecord::Base.transaction(requires_new: true) { package.save }
      Result.new(package:, success: saved)
    rescue ActiveRecord::RecordNotUnique
      failure(package, :name, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(package, :product, :blank)
    end

    private

    # With a variant: its owner, or a creator/admin for a global variant. Without: product owner or admin.
    def allowed?(variant)
      return false if @user.nil?
      return true if @user.admin?
      return variant.owner_user_id == @user.id || (variant.global? && @user.can_edit_catalog?) if variant

      @product.owner_user_id == @user.id
    end

    def failure(package, attribute, error)
      package.errors.add(attribute, error)
      Result.new(package:, success: false)
    end
  end
end
