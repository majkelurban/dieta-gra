module Recipes
  # Adds an ingredient line to a recipe. Allowed for the recipe's author or an admin.
  # The product must be usable by the recipe: global, or private to the author. A public
  # recipe may only use global products (other users could not see a private one).
  # Only ingredient attributes are accepted (symbol keys); unknown keys are ignored.
  #
  # The line is built detached (by ids), so a refused or invalid line never shows up in
  # `recipe.ingredients` in memory.
  #
  # NOTE for the future publish path: this rule is only checked here. Publishing a private
  # recipe (or making a used product private) must re-check that no private product is used.
  # `position` is not assigned automatically; callers pass it (default 0, then ordered by id).
  #
  # Returns a Result with `ingredient` and `success?`. Refusals (including a missing
  # user), a missing recipe or product, validation failures, a product already in the
  # recipe (even under a race) and rows deleted in the meantime give a failed Result.
  # The save uses a savepoint, so the service is safe inside a larger transaction.
  class AddIngredient
    ATTRIBUTES = %i[grams position original_text scale_mode rounding].freeze

    Result = Data.define(:ingredient, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, product:, **attributes)
      @user = user
      @recipe = recipe
      @product = product
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return failure(RecipeIngredient.new(@attributes), :recipe, :required) if @recipe.nil?
      return failure(RecipeIngredient.new(@attributes), :product, :required) if @product.nil?

      ingredient = RecipeIngredient.new(@attributes.merge(recipe_id: @recipe.id, product_id: @product.id))
      ingredient.association(:product).target = @product # for the piece-weight validation
      return failure(ingredient, :base, :not_allowed) unless allowed?
      return failure(ingredient, :base, :product_not_usable) unless product_usable?

      saved = ActiveRecord::Base.transaction(requires_new: true) { ingredient.save }
      Result.new(ingredient:, success: saved)
    rescue ActiveRecord::RecordNotUnique
      failure(ingredient, :product_id, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(ingredient, :base, :recipe_or_product_missing)
    end

    private

    def allowed?
      @user.present? && (@user.admin? || @recipe.author_id == @user.id)
    end

    def product_usable?
      return true if @product.global?

      @recipe.visibility == "private" && @product.owner_user_id == @recipe.author_id
    end

    def failure(ingredient, attribute, error)
      ingredient.errors.add(attribute, error)
      Result.new(ingredient:, success: false)
    end
  end
end
