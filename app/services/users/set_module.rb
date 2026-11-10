module Users
  # Turns a module on or off for a user. Returns the UserModule; check `errors`
  # (or `persisted?`) for an unknown name.
  class SetModule
    def self.call(...) = new(...).call

    def initialize(user:, name:, enabled:)
      @user = user
      @name = name.to_s
      @enabled = enabled
    end

    def call
      attempts = 0
      begin
        user_module = @user.user_modules.find_or_initialize_by(name: @name)
        user_module.enabled = @enabled
        user_module.save
        user_module
      rescue ActiveRecord::RecordNotUnique
        # A concurrent call created the row between our find and insert: retry once.
        attempts += 1
        retry if attempts < 2
        raise
      end
    end
  end
end
