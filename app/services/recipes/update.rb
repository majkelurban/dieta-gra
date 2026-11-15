module Recipes
  # Updates the basic attributes of a recipe (not visibility: use Publish / Unpublish) and optionally the photo.
  # Allowed for the author or an admin. Returns Result(recipe, error): :not_allowed, :invalid.
  class Update
    ATTRIBUTES = %i[name meal_type meal_types batch_servings prep_minutes source_text source notes].freeze

    Result = Data.define(:recipe, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, recipe:, photo: nil, remove_photo: false, **attributes)
      @user = user
      @recipe = recipe
      @photo = photo.respond_to?(:content_type) ? photo : nil
      @remove_photo = remove_photo
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      return Result.new(@recipe, :not_allowed) unless @user && (@user.admin? || @recipe.author_id == @user.id)

      @recipe.assign_attributes(@attributes)
      @recipe.photo.attach(@photo) if @photo.present?
      @recipe.photo.purge if @remove_photo && @photo.blank? && @recipe.photo.attached?
      @recipe.save ? Result.new(@recipe, nil) : Result.new(@recipe, :invalid)
    rescue ActiveRecord::RecordNotUnique
      @recipe.errors.add(:name, :taken)
      Result.new(@recipe, :invalid)
    end
  end
end
