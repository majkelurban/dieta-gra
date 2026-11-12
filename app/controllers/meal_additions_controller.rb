# Adding a recipe to the plan: pick a recipe (search), choose days / start / kcal, confirm a
# replacement when the slot is taken. The work itself is MealPlans::AddEntries.
class MealAdditionsController < ApplicationController
  before_action :load_context

  def new
    if params[:recipe_id].present?
      @recipe = visible_recipes.find(params[:recipe_id])
      @days = 1
    else
      @query = params[:q].to_s.strip.first(100)
      @recipes = search(@query)
    end
  end

  def create
    @recipe = visible_recipes.find(params[:recipe_id])
    @days = Integer(params[:days].to_s, 10, exception: false)
    result = MealPlans::AddEntries.call(user: Current.user, recipe: @recipe, from: @date, days: @days,
                                        meal_type: @meal_type, target_kcal: target_kcal,
                                        replace: params[:replace] == "1", confirmed_ids: confirmed_ids)
    respond_to_result(result)
  end

  private

  def respond_to_result(result)
    if result.needs_confirmation?
      @conflicts = result.conflicts
      @skipped = result.skipped
      render :confirm
    elsif result.success?
      redirect_to root_path(date: @date), notice: added_notice(result), status: :see_other
    else
      @days ||= 1
      flash.now[:alert] = t("additions.errors.#{result.error}")
      render :new, status: :unprocessable_content
    end
  end

  def load_context
    @date = FoodLog::Entries.parse_date(params[:date]) || FoodLog::Entries.today_for(Current.user)
    @meal_type = Recipe::MEAL_TYPES.include?(params[:meal_type]) ? params[:meal_type] : "breakfast"
  end

  def visible_recipes = Recipe.visible_to(Current.user)

  def search(query)
    scope = visible_recipes.where(meal_type: @meal_type)
    scope = scope.where("recipes.name ILIKE ?", "%#{Recipe.sanitize_sql_like(query)}%") if query.present?
    scope.order(:name).limit(50)
  end

  # Blank means "the recipe as stored". Anything unparsable becomes 0, which the service rejects.
  def target_kcal
    raw = params[:target_kcal].to_s.strip.tr(",", ".")
    return nil if raw.empty?

    BigDecimal(raw, exception: false) || 0
  end

  def confirmed_ids
    Array(params[:confirmed_ids]).map(&:to_s)
  end

  def added_notice(result)
    notice = t("flash.additions.added", count: result.entries.size)
    return notice if result.skipped.empty?

    "#{notice} #{t("flash.additions.skipped", days: result.skipped.map { l(_1, format: :short_date) }.to_sentence)}"
  end
end
