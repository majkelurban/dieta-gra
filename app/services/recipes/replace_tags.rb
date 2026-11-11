module Recipes
  # Replaces ALL tags of a recipe with the given list of strings. Tags are squished and
  # lowercased; duplicates (after that) are dropped; blank entries are errors. Allowed for the
  # recipe's author or an admin (the user object is trusted for the current request). All or
  # nothing. Locking, reset and the writers rule are the same as in ReplaceSteps.
  #
  # The limit of 30 applies to the INPUT list (duplicates count), checked before any work.
  # Non-strings, NUL bytes and invalid UTF-8 are :invalid_input.
  #
  # Returns a Result with `tags` (built records) and `error`/`success?`. Errors:
  # :recipe_missing, :not_allowed, :invalid_input, :too_many, :invalid (see errors on `tags`),
  # :recipe_gone.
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
      return failure(:invalid_input) unless @tags.is_a?(Array) && @tags.all? { clean_string?(_1) }
      return failure(:too_many) if @tags.size > MAX_TAGS
      return failure(:not_allowed) unless allowed?(@recipe)

      built = []
      error = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        locked = Recipe.lock("FOR NO KEY UPDATE").find(@recipe.id)
        unless allowed?(locked)
          error = :not_allowed
          raise ActiveRecord::Rollback
        end

        RecipeTag.where(recipe_id: locked.id).delete_all
        built = @tags.map { |tag| RecipeTag.new(recipe: locked, tag:) }.uniq(&:tag)
        unless built.map(&:valid?).all?
          error = :invalid
          raise ActiveRecord::Rollback
        end

        built.each { |tag| tag.save!(validate: false) }
      end
      @recipe.tags.reset if error.nil?
      error ? failure(error, built) : Result.new(tags: built, error: nil)
    rescue ActiveRecord::RecordNotFound
      failure(:recipe_gone)
    end

    private

    def clean_string?(value) = value.is_a?(String) && value.valid_encoding? && !value.include?("\0")

    def allowed?(recipe) = @user.present? && (@user.admin? || recipe.author_id == @user.id)

    def failure(error, tags = []) = Result.new(tags:, error:)
  end
end
