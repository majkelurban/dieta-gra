module Recipes
  # Replaces ALL steps of a recipe with the given list, in order (position = index). Allowed
  # for the recipe's author or an admin. `steps` is an array of hashes with `body`, `minutes`,
  # `hands_on`; other keys (e.g. `position`, `recipe_id`) are ignored. An empty list removes
  # all steps. All or nothing: on any problem nothing changes.
  #
  # The recipe row is locked inside the transaction, so two concurrent replacements run one
  # after another and authorization is checked against fresh data.
  #
  # Returns a Result with `steps` (built records, invalid ones carry errors), `error` and
  # `success?`. Errors: :recipe_missing, :not_allowed, :invalid_input (not an array of hashes),
  # :too_many (over 100), :invalid (see errors on `steps`), :recipe_gone.
  class ReplaceSteps
    ATTRIBUTES = %i[body minutes hands_on].freeze
    MAX_STEPS = 100

    Result = Data.define(:steps, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, steps:)
      @user = user
      @recipe = recipe
      @steps = steps
    end

    def call
      return failure(:recipe_missing) if @recipe.nil?
      return failure(:invalid_input) unless @steps.is_a?(Array) && @steps.all?(Hash)
      return failure(:too_many) if @steps.size > MAX_STEPS

      built = @steps.each_with_index.map do |attrs, index|
        RecipeStep.new(attrs.symbolize_keys.slice(*ATTRIBUTES).merge(recipe_id: @recipe.id, position: index))
      end
      return failure(:not_allowed, built) unless allowed?(@recipe)

      error = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        locked = Recipe.lock.find(@recipe.id)
        unless allowed?(locked)
          error = :not_allowed
          raise ActiveRecord::Rollback
        end

        RecipeStep.where(recipe_id: locked.id).delete_all
        # Validated after the old rows are gone (uniqueness) and the recipe is locked (existence).
        # `map` then `all?` on purpose: every record is validated, so each exposes its errors.
        unless built.map(&:valid?).all?
          error = :invalid
          raise ActiveRecord::Rollback # restores the deleted rows
        end

        built.each { |step| step.save!(validate: false) }
      end
      error ? failure(error, built) : Result.new(steps: built, error: nil)
    rescue ActiveRecord::RecordNotFound, ActiveRecord::InvalidForeignKey
      failure(:recipe_gone, built || [])
    end

    private

    def allowed?(recipe) = @user.present? && (@user.admin? || recipe.author_id == @user.id)

    def failure(error, steps = []) = Result.new(steps:, error:)
  end
end
