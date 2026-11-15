module Recipes
  # Makes a recipe public. Needs the creator or admin role, an author or admin actor, at least one ingredient, and only
  # global products among the ingredients (other users could not see a private product).
  # Errors: :not_allowed, :no_ingredients, :private_products, :invalid.
  class Publish
    Result = Data.define(:recipe, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    # `visibility`: "public" (everybody) or "plan_only" (only people who took a plan containing the recipe).
    def initialize(user:, recipe:, visibility: "public")
      @user = user
      @recipe = recipe
      @visibility = visibility.to_s
    end

    def call
      return fail_with(:invalid) unless %w[public plan_only].include?(@visibility)
      return fail_with(:not_allowed) unless @user&.can_publish_recipes? && (@user.admin? || @recipe.author_id == @user.id)
      return fail_with(:no_ingredients) if @recipe.ingredients.none?
      return fail_with(:private_products) if @recipe.ingredients.joins(:product).where.not(products: { owner_user_id: nil }).exists?

      return fail_with(:in_use) if @recipe.visibility == "public" && @visibility != "public" && @recipe.in_use_by_others?

      @recipe.update!(visibility: @visibility)
      Result.new(@recipe, nil)
    end

    private

    def fail_with(error) = Result.new(@recipe, error)
  end

  # Back to private. Same permission rule as editing (author or admin).
  class Unpublish
    def self.call(user:, recipe:)
      return Publish::Result.new(recipe, :not_allowed) unless user && (user.admin? || recipe.author_id == user.id)

      return Publish::Result.new(recipe, :in_use) if recipe.in_use_by_others?

      recipe.update!(visibility: "private")
      Publish::Result.new(recipe, nil)
    end
  end
end
