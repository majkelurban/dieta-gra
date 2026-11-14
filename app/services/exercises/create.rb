module Exercises
  # A private exercise of `user`. Only catalogue attributes are accepted (symbol keys), so ownership cannot come from params.
  # Returns a Result; a duplicate name (also under a race) is a failed Result with an error on `exercise`.
  class Create
    ATTRIBUTES = %i[name muscle_group kind equipment instructions].freeze

    Result = Data.define(:exercise, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(user:, **attributes)
      @user = user
      @attributes = attributes.slice(*ATTRIBUTES)
    end

    def call
      exercise = Exercise.new(@attributes.merge(owner_user: @user))
      return Result.new(exercise:, success: false).tap { exercise.errors.add(:base, :blank) } if @user.nil?

      Result.new(exercise:, success: exercise.save)
    rescue ActiveRecord::RecordNotUnique
      exercise.errors.add(:name, :taken)
      Result.new(exercise:, success: false)
    end
  end
end
