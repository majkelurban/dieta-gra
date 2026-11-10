module Recipes
  # Creates a recipe authored by `user`. Anyone can create private recipes (only the
  # author sees them). Public recipes and the `dietitian` quality mark need a creator or
  # an admin. Only recipe attributes are accepted (symbol keys), so the author cannot be
  # set through params; unknown keys are ignored.
  #
  # Returns a Result with `recipe` and `success?`. A missing user, refusals, validation
  # failures, a duplicate name (even under a race) and an author deleted in the meantime
  # give a failed Result. The save uses a savepoint, so the service is safe inside a
  # larger transaction.
  class Create
    ATTRIBUTES = %i[name meal_type servings prep_minutes source_text source quality notes visibility].freeze

    Result = Data.define(:recipe, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, **attributes)
      @user = user
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return failure(Recipe.new(@attributes), :author, :blank) if @user.nil?

      recipe = Recipe.new(@attributes.merge(author_id: @user.id))
      return failure(recipe, :visibility, :not_allowed) if recipe.visibility == "public" && !trusted?
      return failure(recipe, :quality, :not_allowed) if recipe.quality == "dietitian" && !trusted?

      saved = ActiveRecord::Base.transaction(requires_new: true) { recipe.save }
      Result.new(recipe:, success: saved)
    rescue ActiveRecord::RecordNotUnique
      failure(recipe, :name, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(recipe, :author, :blank)
    end

    private

    def trusted?
      @user.creator? || @user.admin?
    end

    def failure(recipe, attribute, error)
      recipe.errors.add(attribute, error)
      Result.new(recipe:, success: false)
    end
  end
end
