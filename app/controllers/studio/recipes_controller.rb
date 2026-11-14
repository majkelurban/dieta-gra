module Studio
  # The creator's recipes: own ones (an admin sees all). Every action is scoped, so a creator never touches someone else's recipe.
  class RecipesController < BaseController
    before_action :set_recipe, only: %i[edit update destroy publish unpublish add_ingredient remove_ingredient replace_steps replace_tags]

    FIELDS = %i[name meal_type batch_servings prep_minutes source notes].freeze

    def index
      @recipes = scope.includes(:author).order(:name).to_a
    end

    def new
      @recipe = Recipe.new(meal_type: "lunch", batch_servings: 1)
    end

    def create
      result = ::Recipes::Create.call(user: Current.user, **recipe_params.to_h.symbolize_keys)
      if result.success?
        redirect_to edit_studio_recipe_path(result.recipe), status: :see_other, notice: t("studio.recipes.created")
      else
        @recipe = result.recipe
        render :new, status: :unprocessable_content
      end
    end

    def edit
      load_edit
    end

    def update
      result = ::Recipes::Update.call(user: Current.user, recipe: @recipe, photo: params.dig(:recipe, :photo), remove_photo: params[:remove_photo].present?,
                                      **recipe_params.to_h.symbolize_keys)
      return redirect_back_with(result.success? ? { notice: t("studio.recipes.saved") } : { alert: @recipe.errors.full_messages.to_sentence }) if result.success? || result.error == :not_allowed

      load_edit
      render :edit, status: :unprocessable_content
    end

    def destroy
      @recipe.destroy
      redirect_to studio_recipes_path, status: :see_other, notice: t("studio.recipes.deleted")
    end

    def publish
      result = ::Recipes::Publish.call(user: Current.user, recipe: @recipe)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.published") } : { alert: t("studio.recipes.errors.#{result.error}") })
    end

    def unpublish
      ::Recipes::Unpublish.call(user: Current.user, recipe: @recipe)
      redirect_back_with(notice: t("studio.recipes.unpublished"))
    end

    def add_ingredient
      product = Product.visible_to(Current.user).find_by(id: params[:product_id])
      grams = params[:grams].to_s.tr(",", ".")
      result = ::Recipes::AddIngredient.call(user: Current.user, recipe: @recipe, product:, grams:, position: @recipe.ingredients.count)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.ingredient_added") } : { alert: t("studio.recipes.errors.ingredient") })
    end

    def remove_ingredient
      @recipe.ingredients.find_by(id: params[:ingredient_id])&.destroy
      redirect_back_with(notice: t("studio.recipes.ingredient_removed"))
    end

    def replace_steps
      steps = params[:steps].to_s.lines.map(&:strip).compact_blank.map { { body: _1, hands_on: true } }
      result = ::Recipes::ReplaceSteps.call(user: Current.user, recipe: @recipe, steps:)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.saved") } : { alert: t("studio.recipes.errors.steps") })
    end

    def replace_tags
      tags = params[:tags].to_s.split(",").map(&:strip).compact_blank
      result = ::Recipes::ReplaceTags.call(user: Current.user, recipe: @recipe, tags:)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.saved") } : { alert: t("studio.recipes.errors.tags") })
    end

    private

    def scope = Current.user.admin? ? Recipe.all : Current.user.recipes

    def set_recipe = @recipe = scope.find(params[:id])

    def recipe_params = params.expect(recipe: FIELDS).except(:photo)

    def redirect_back_with(flash_opts)
      redirect_to edit_studio_recipe_path(@recipe), status: :see_other, **flash_opts
    end

    def load_edit
      @query = params[:q].to_s.squish.first(100)
      @products = @query.empty? ? [] : Products::Search.call(user: Current.user, query: @query, limit: 10).select(&:global?)
      @recipe = Recipe.includes(:tags, :steps, ingredients: :product).with_attached_photo.find(@recipe.id)
    end
  end
end
