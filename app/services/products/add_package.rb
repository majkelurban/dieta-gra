module Products
  # Adds a package (e.g. "cottage cheese 200 g", "eggs x10") to a product.
  # Allowed for the owner of a private product, or for an admin on any product.
  # Only package attributes are accepted (symbol keys); unknown keys are ignored.
  #
  # Returns a Result with `package` and `success?`. Validation failures, a duplicate
  # name (even under a race) and a product deleted in the meantime give a failed Result.
  class AddPackage
    ATTRIBUTES = %i[name grams pieces store].freeze

    Result = Data.define(:package, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, product:, **attributes)
      @user = user
      @product = product
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      package = @product.packages.build(@attributes)
      return failure(package, :base, :not_allowed) unless allowed?

      Result.new(package:, success: package.save)
    rescue ActiveRecord::RecordNotUnique
      failure(package, :name, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(package, :product, :blank)
    end

    private

    def allowed?
      @user.admin? || @product.owner_user_id == @user.id
    end

    def failure(package, attribute, error)
      package.errors.add(attribute, error)
      Result.new(package:, success: false)
    end
  end
end
