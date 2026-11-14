module Supplements
  # Hides a supplement from the checklist (history stays). Errors: :user_required, :not_found.
  class Archive
    def self.call(...) = new(...).call

    def initialize(user:, supplement:)
      @user = user
      @supplement = supplement
    end

    def call
      return Result.new(supplement: nil, error: :user_required) if @user.nil?

      record = @user.supplements.active.find_by(id: @supplement&.id)
      return Result.new(supplement: nil, error: :not_found) if record.nil?

      record.update!(active: false)
      Result.new(supplement: record, error: nil)
    end
  end
end
