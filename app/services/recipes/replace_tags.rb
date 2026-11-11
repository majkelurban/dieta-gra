module Recipes
  # Replaces ALL tags of a recipe with the given list of strings. Tags are squished and
  # lowercased; duplicates (after that) are dropped; blank entries are errors. Allowed for the
  # recipe's author or an admin. All or nothing. The recipe row is locked inside the
  # transaction (same reasons as ReplaceSteps).
  #
  # Returns a Result with `tags` (built records) and `error`/`success?`. Errors:
  # :recipe_missing, :not_allowed, :invalid_input (not an array of strings), :too_many (over 30),
  # :invalid (see errors on `tags`), :recipe_gone.
  class ReplaceTags
    MAX_TAGS = 30

    Result = Data.define(:tags, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, tags:)
      @user = user
      @recipe = recipe
      @tags = tags
    end

    def call
      return failure(:recipe_missing) if @recipe.nil?
      return failure(:invalid_input) unless @tags.is_a?(Array) && @tags.all?(String)

      built = @tags.map { |tag| RecipeTag.new(recipe_id: @recipe.id, tag:) }.uniq(&:tag)
      return failure(:too_many) if built.size > MAX_TAGS
      return failure(:not_allowed, built) unless allowed?(@recipe)

      error = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        locked = Recipe.lock.find(@recipe.id)
        unless allowed?(locked)
          error = :not_allowed
          raise ActiveRecord::Rollback
        end

        RecipeTag.where(recipe_id: locked.id).delete_all
        # Validated after the old rows are gone (uniqueness) and the recipe is locked (existence).
        # `map` then `all?` on purpose: every record is validated, so each exposes its errors.
        unless built.map(&:valid?).all?
          error = :invalid
          raise ActiveRecord::Rollback # restores the deleted rows
        end

        built.each { |tag| tag.save!(validate: false) }
      end
      error ? failure(error, built) : Result.new(tags: built, error: nil)
    rescue ActiveRecord::RecordNotFound, ActiveRecord::InvalidForeignKey
      failure(:recipe_gone, built || [])
    end

    private

    def allowed?(recipe) = @user.present? && (@user.admin? || recipe.author_id == @user.id)

    def failure(error, tags = []) = Result.new(tags:, error:)
  end
end
