module CreatorPlans
  # Creates or updates a plan (not its visibility). Allowed for creators/admins; only the author (or an admin) edits.
  # Shortening days_count drops entries beyond the new length. Errors: :not_allowed, :invalid.
  class Save
    ATTRIBUTES = %i[name description days_count kcal_base].freeze
    Result = Data.define(:plan, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, plan: nil, **attributes)
      @user = user
      @plan = plan
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return Result.new(@plan, :not_allowed) unless @user&.can_edit_catalog?

      @plan ||= CreatorPlan.new(author: @user)
      return Result.new(@plan, :not_allowed) unless @plan.new_record? || @user.admin? || @plan.author_id == @user.id

      ok = ActiveRecord::Base.transaction do
        @plan.assign_attributes(@attributes)
        @plan.save && @plan.entries.where("day_index > ?", @plan.days_count).destroy_all
      end
      ok ? Result.new(@plan, nil) : Result.new(@plan, :invalid)
    rescue ActiveRecord::RecordNotUnique
      @plan.errors.add(:name, :taken)
      Result.new(@plan, :invalid)
    end
  end

  # Adds a recipe to a day/slot. A public plan accepts only public or plan-only recipes. Errors: :not_allowed, :not_found, :invalid, :recipe_private.
  class AddEntry
    Result = Data.define(:entry, :error) do
      def success? = error.nil?
    end

    def self.call(user:, plan:, recipe_id:, day_index:, meal_type:)
      return Result.new(nil, :not_allowed) unless user && (user.admin? || plan.author_id == user.id)

      recipe = Recipe.visible_to(user).find_by(id: recipe_id.to_s)
      return Result.new(nil, :not_found) if recipe.nil?
      return Result.new(nil, :recipe_private) if plan.public? && recipe.visibility == "private"
      return Result.new(nil, :not_found) unless recipe.visibility == "public" || recipe.author_id == plan.author_id || user.admin?

      day = Integer(day_index.to_s, exception: false)
      last = plan.entries.where(day_index: day, meal_type: meal_type.to_s).maximum(:position)
      entry = plan.entries.build(recipe:, day_index: day, meal_type: meal_type.to_s, position: last ? last + 1 : 0)
      entry.save ? Result.new(entry, nil) : Result.new(entry, :invalid)
    end
  end

  # Public plans contain only public recipes, have at least one entry. Back to private always works (author/admin).
  class SetVisibility
    Result = Data.define(:plan, :error) do
      def success? = error.nil?
    end

    def self.call(user:, plan:, public:)
      return Result.new(plan, :not_allowed) unless user&.can_publish_recipes? && (user.admin? || plan.author_id == user.id)

      if public
        return Result.new(plan, :no_entries) if plan.entries.none?
        return Result.new(plan, :recipe_private) if plan.entries.joins(:recipe).where(recipes: { visibility: "private" }).exists?
      end
      plan.update!(visibility: public ? "public" : "private")
      Result.new(plan, nil)
    end
  end
end
