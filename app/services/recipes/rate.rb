module Recipes
  # Saves the user's rating of a recipe (upsert: one row per user and recipe, the latest wins).
  # `score` is -1, 0 or 1 (an Integer, nothing else). `note` is optional: when it is not passed the
  # stored note stays; when passed it is stripped, blank means none, at most 200 characters.
  # The recipe must be visible to the user (public or own), otherwise :not_found.
  # Returns a result with `rating`, `success?` and errors on `rating` (:not_found, :invalid_score,
  # :note_invalid, or the model's validation errors).
  class Rate
    NOT_PASSED = Object.new.freeze
    ATTEMPTS = 3

    Result = Data.define(:rating, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, score:, note: NOT_PASSED)
      @user = user
      @recipe = recipe
      @score = score
      @note = note
    end

    def call
      return failure(:not_found) if @user.nil? || @recipe.nil? || !Recipe.visible_to(@user).exists?(@recipe.id)
      return failure(:invalid_score) unless @score.is_a?(Integer) && RecipeRating::SCORES.include?(@score)
      return failure(:note_invalid) unless @note.equal?(NOT_PASSED) || @note.nil? || @note.is_a?(String)

      save
    end

    private

    # A parallel first rating can hit the unique index; try again (it is then an update), a few times at most.
    def save
      attempts = 0
      begin
        attempts += 1
        rating = RecipeRating.find_or_initialize_by(user_id: @user.id, recipe_id: @recipe.id)
        rating.score = @score
        rating.note = @note.to_s.strip.presence unless @note.equal?(NOT_PASSED)
        RecipeRating.transaction(requires_new: true) { rating.save }
        Game::Hooks.rated(@user, rating) if rating.errors.empty?
        Result.new(rating:, success: rating.errors.empty?)
      rescue ActiveRecord::RecordNotUnique
        retry if attempts < ATTEMPTS
        failure(:conflict)
      rescue ActiveRecord::InvalidForeignKey
        failure(:not_found)
      end
    end

    def failure(error)
      rating = RecipeRating.new
      rating.errors.add(:base, error)
      Result.new(rating:, success: false)
    end
  end
end
