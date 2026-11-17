module Studio
  # The creator's recipes: own ones (an admin sees all). Every action is scoped, so a creator never touches someone else's recipe.
  class RecipesController < BaseController
    before_action :set_recipe, only: %i[edit update destroy publish unpublish add_to_plan add_ingredient remove_ingredient replace_steps replace_tags]

    FIELDS = [ :name, :batch_servings, :prep_minutes, :source, :notes, { meal_types: [] } ].freeze

    def index
      @recipes = scope.includes(:author).order(:name).limit(LIST_LIMIT).to_a
    end

    def new
      meal = Recipe::MEAL_TYPES.include?(params[:meal_type]) ? params[:meal_type] : "lunch"
      @recipe = Recipe.new(meal_type: meal, batch_servings: 1)
      @target_plan = target_plan
      @known_tags = known_tags
    end

    def create
      result = ::Recipes::Create.call(user: Current.user, **recipe_params.to_h.symbolize_keys)
      if result.success?
        save_extras(result.recipe)
        plan = target_plan
        added = plan && ::CreatorPlans::AddEntry.call(user: Current.user, plan:, recipe_id: result.recipe.id, day_index: params[:day_index], meal_type: params[:meal_type].presence || result.recipe.meal_type).success?
        redirect_to edit_studio_recipe_path(result.recipe, plan_id: (plan&.id if added)), status: :see_other,
                    notice: added ? t("studio.recipes.created_in_plan", plan: plan.name) : t("studio.recipes.created")
      else
        @recipe = result.recipe
        @known_tags = known_tags
        @target_plan = target_plan
        render :new, status: :unprocessable_content
      end
    end

    def add_to_plan
      plan = scope_plans.find_by(id: params[:plan_id])
      result = plan && ::CreatorPlans::AddEntry.call(user: Current.user, plan:, recipe_id: @recipe.id, day_index: params[:day_index], meal_type: params[:meal_type])
      if result&.success?
        redirect_back_with(notice: t("studio.recipes.added_to_plan", plan: plan.name))
      else
        redirect_back_with(alert: t("studio.plans.errors.#{result&.error || :not_found}"))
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
      return redirect_back_with(alert: t("studio.recipes.errors.in_use")) if @recipe.in_use_by_others?

      @recipe.destroy
      redirect_to studio_recipes_path, status: :see_other, notice: t("studio.recipes.deleted")
    end

    def publish
      result = ::Recipes::Publish.call(user: Current.user, recipe: @recipe, visibility: params[:visibility].presence || "public")
      redirect_back_with(result.success? ? { notice: t("studio.recipes.published") } : { alert: t("studio.recipes.errors.#{result.error}") })
    end

    def unpublish
      result = ::Recipes::Unpublish.call(user: Current.user, recipe: @recipe)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.unpublished") } : { alert: t("studio.recipes.errors.#{result.error}") })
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
      result = ::Recipes::ReplaceSteps.call(user: Current.user, recipe: @recipe, steps: parsed_steps)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.saved") } : { alert: t("studio.recipes.errors.steps") })
    end

    def replace_tags
      result = ::Recipes::ReplaceTags.call(user: Current.user, recipe: @recipe, tags: parsed_tags)
      redirect_back_with(result.success? ? { notice: t("studio.recipes.saved") } : { alert: t("studio.recipes.errors.tags") })
    end

    private

    def scope_plans = Current.user.admin? ? CreatorPlan.all : Current.user.creator_plans

    def target_plan = scope_plans.find_by(id: params[:plan_id])

    def known_tags = RecipeTag.where(recipe_id: ::Recipe.visible_to(Current.user).select(:id)).group(:tag).order(Arel.sql("COUNT(*) DESC"), :tag).limit(300).pluck(:tag)

    def parsed_tags = params[:tags].to_s.split(",").map(&:strip).compact_blank

    def parsed_steps
      raw = params[:steps]
      raw = raw.map { _1.respond_to?(:permit) ? _1.permit(:body, :minutes).to_h : {} } if raw.is_a?(Array)
      raw = raw.to_s.lines.map { { "body" => _1 } } unless raw.is_a?(Array)
      raw.filter_map { |s| body = s["body"].to_s.strip; { body:, minutes: s["minutes"].presence, hands_on: true } if body.present? }
    end

    # Photo, steps and tags sent together with the new recipe (the editor offers them right away).
    def save_extras(recipe)
      ::Recipes::Update.call(user: Current.user, recipe:, photo: params.dig(:recipe, :photo)) if params.dig(:recipe, :photo).present?
      ::Recipes::ReplaceSteps.call(user: Current.user, recipe:, steps: parsed_steps) if parsed_steps.any?
      ::Recipes::ReplaceTags.call(user: Current.user, recipe:, tags: parsed_tags) if parsed_tags.any?
    end

    def scope = Current.user.admin? ? Recipe.all : Current.user.recipes

    def set_recipe = @recipe = scope.find(params[:id])

    def recipe_params = params.expect(recipe: FIELDS).except(:photo)

    def redirect_back_with(flash_opts)
      redirect_to edit_studio_recipe_path(@recipe), status: :see_other, **flash_opts
    end

    def load_edit
      @query = params[:q].to_s.squish.first(100)
      @my_plans = scope_plans.order(:name).to_a
      @back_plan = scope_plans.find_by(id: params[:plan_id])
      @products = @query.empty? ? [] : Products::Search.call(user: Current.user, query: @query, limit: 10).select(&:global?)
      @known_tags = known_tags
      @recipe = Recipe.includes(:tags, :steps, ingredients: :product).with_attached_photo.find(@recipe.id)
    end
  end
end
