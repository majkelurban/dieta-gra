module Recipes
  # Replaces ALL steps of a recipe with the given list, in order (position = index). Allowed
  # for the recipe's author or an admin (the user object is trusted for the current request).
  # `steps` is an array of hashes (string or symbol keys) with `body` (String), `minutes`
  # (nil, Integer or digit string) and `hands_on` (true/false); other keys (`position`,
  # `recipe_id`) are ignored. Anything else, a NUL byte or invalid UTF-8 is :invalid_input.
  # An empty list removes all steps. All or nothing: on any problem the old steps stay.
  # `ActionController::Parameters` is not accepted: call `.to_h` after `permit`.
  #
  # The recipe row is locked (FOR NO KEY UPDATE) inside the transaction, so concurrent
  # replacements run one after another and authorization is checked against fresh data.
  # Child inserts by other services are not blocked. Every writer of these rows must go
  # through this service. After success the caller's `recipe.steps` is reset.
  #
  # Returns a Result with `steps` (built records, invalid ones carry errors), `error` and
  # `success?`. Errors: :recipe_missing, :not_allowed, :invalid_input, :too_many (over 100),
  # :invalid (see errors on `steps`), :recipe_gone.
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
      return failure(:invalid_input) unless @steps.is_a?(Array) && @steps.all? { valid_step?(_1) }
      return failure(:too_many) if @steps.size > MAX_STEPS
      return failure(:not_allowed) unless allowed?(@recipe)

      built = []
      error = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        locked = Recipe.lock("FOR NO KEY UPDATE").find(@recipe.id)
        unless allowed?(locked)
          error = :not_allowed
          raise ActiveRecord::Rollback
        end

        RecipeStep.where(recipe_id: locked.id).delete_all
        built = @steps.each_with_index.map do |attrs, index|
          RecipeStep.new(attrs.symbolize_keys.slice(*ATTRIBUTES).merge(recipe: locked, position: index))
        end
        # `map` then `all?` on purpose: every record is validated, so each exposes its errors.
        unless built.map(&:valid?).all?
          error = :invalid
          raise ActiveRecord::Rollback # restores the deleted rows
        end

        built.each { |step| step.save!(validate: false) }
      end
      @recipe.steps.reset if error.nil?
      error ? failure(error, built) : Result.new(steps: built, error: nil)
    rescue ActiveRecord::RecordNotFound # the recipe row is gone (the lock makes later FK errors impossible)
      failure(:recipe_gone)
    end

    private

    def valid_step?(attrs)
      return false unless attrs.is_a?(Hash)

      attrs = attrs.symbolize_keys
      clean_string?(attrs[:body]) &&
        (attrs[:minutes].nil? || attrs[:minutes].is_a?(Integer) || attrs[:minutes].to_s.match?(/\A\d{1,9}\z/)) &&
        (!attrs.key?(:hands_on) || [ true, false ].include?(attrs[:hands_on]))
    end

    def clean_string?(value) = value.is_a?(String) && value.valid_encoding? && !value.include?("\0")

    def allowed?(recipe) = @user.present? && (@user.admin? || recipe.author_id == @user.id)

    def failure(error, steps = []) = Result.new(steps:, error:)
  end
end
