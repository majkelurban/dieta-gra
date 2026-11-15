# Adding a recipe to the plan: browse recipes (search, tag filter), open one (photo, ingredients,
# steps), pick a ready-made kcal variant and add it; confirm a replacement when the slot is
# taken. The work itself is MealPlans::AddEntries.
class MealAdditionsController < ApplicationController
  MAX_TAG_FILTERS = 5

  before_action :load_context

  def new
    if params[:recipe_id].present?
      load_recipe(visible_recipes.find(params[:recipe_id]))
      @days = 1
    else
      load_list
    end
  end

  def create
    recipe = visible_recipes.find(params[:recipe_id])
    @days = params[:days].blank? ? 1 : Integer(params[:days].to_s, 10, exception: false)
    load_recipe(recipe)
    target = chosen_target
    return render_error(:invalid_target) if target == :invalid

    result = MealPlans::AddEntries.call(user: Current.user, recipe:, from: @date, days: @days,
                                        meal_type: @meal_type, target_kcal: target,
                                        replace: params[:replace] == "1", confirmed_ids: confirmed_ids)
    respond_to_result(result)
  end

  private

  def respond_to_result(result)
    if result.needs_confirmation?
      @conflicts = result.conflicts
      render :confirm
    elsif result.success?
      redirect_to root_path(date: @date), notice: added_notice(result), status: :see_other
    else
      render_error(result.error)
    end
  end

  def render_error(error)
    @days ||= 1
    flash.now[:alert] = t("additions.errors.#{error}")
    render :new, status: :unprocessable_content
  end

  def load_context
    @meal_type = params[:meal_type].presence || "breakfast"
    return head :not_found unless Recipe::MEAL_TYPES.include?(@meal_type)

    # A missing date means today; a present but broken one is an error, never a silent "today".
    @date = params[:date].blank? ? FoodLog::Entries.today_for(Current.user) : FoodLog::Entries.parse_date(params[:date])
    head :not_found if @date.nil? || !MealPlans::Support.plannable?(@date, FoodLog::Entries.today_for(Current.user))
  end

  def visible_recipes = Recipe.visible_to(Current.user)

  def load_list
    @query = params[:q].to_s.strip.first(100)
    base = visible_recipes.where(meal_type: @meal_type).or(visible_recipes.where("recipes.meal_types && ARRAY[?]::varchar[]", [ @meal_type ]))
    base = base.where("recipes.name ILIKE ?", "%#{Recipe.sanitize_sql_like(@query)}%") if @query.present?
    @available_tags = RecipeTag.where(recipe_id: base.select(:id)).distinct.order(:tag).limit(40).pluck(:tag)
    @tags = Array(params[:tags]).map { _1.to_s.squish.downcase }.select(&:present?).uniq.first(MAX_TAG_FILTERS)
    @tags.each { |tag| base = base.where(id: RecipeTag.where(tag:).select(:recipe_id)) }
    @recipes = base.includes(:tags).with_attached_photo.order(:name).limit(50)
  end

  def load_recipe(recipe)
    @recipe = Recipe.includes(:tags, :steps, ingredients: :product).with_attached_photo.find(recipe.id)
    @variants = Recipes::KcalVariants.call(recipe: @recipe).variants
  end

  # The kcal comes from the ready-made variants only: blank is the recipe as stored, anything else
  # must be one of the offered targets.
  def chosen_target
    raw = params[:target_kcal].to_s
    return nil if raw.empty?

    target = BigDecimal(raw, exception: false)
    @variants.find { _1.target_kcal == target }&.target_kcal || :invalid
  end

  def confirmed_ids = Array(params[:confirmed_ids]).map(&:to_s)

  def added_notice(result)
    notice = t("flash.additions.added", count: result.entries.size)
    return notice if result.skipped.empty?

    "#{notice} #{t("flash.additions.skipped", days: result.skipped.map { l(_1, format: :short_date) }.to_sentence)}"
  end
end
