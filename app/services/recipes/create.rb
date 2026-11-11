module Recipes
  # Creates a recipe authored by `user`. Anyone can create private recipes (only the
  # author sees them). Public recipes and the `dietitian` quality mark need a creator or
  # an admin. Only recipe attributes are accepted (symbol keys), so the author cannot be
  # set through params; unknown keys are ignored.
  #
  # The role is checked when publishing, not afterwards: if an author later loses the creator
  # role, recipes already published stay public; they just cannot create new public ones.
  #
  # Returns a Result with `recipe` and `success?`. A missing user, refusals, validation
  # failures, a duplicate name (even under a race) and an author deleted in the meantime
  # give a failed Result. The save uses a savepoint, so the service is safe inside a
  # larger transaction.
  class Create
    ATTRIBUTES = %i[name meal_type batch_servings prep_minutes source_text source quality notes visibility].freeze

    Result = Data.define(:recipe, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, **attributes)
      @user = user
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return failure(Recipe.new(@attributes), :author, :required) if @user.nil?

      recipe = Recipe.new(@attributes.merge(author_id: @user.id))
      return failure(recipe, :visibility, :not_allowed) if recipe.visibility == "public" && !@user.can_publish_recipes?
      return failure(recipe, :quality, :not_allowed) if recipe.quality == "dietitian" && !@user.can_publish_recipes?

      saved = ActiveRecord::Base.transaction(requires_new: true) { recipe.save }
      Result.new(recipe:, success: saved)
    rescue ActiveRecord::RecordNotUnique
      failure(recipe, :name, :taken)
    rescue ActiveRecord::InvalidForeignKey
      failure(recipe, :author, :required)
    end

    private

    def failure(recipe, attribute, error)
      recipe.errors.add(attribute, error)
      Result.new(recipe:, success: false)
    end
  end
end
