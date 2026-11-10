module Users
  # Turns a module on or off for a user. Returns the UserModule; check `errors` for an unknown name.
  class SetModule
    def self.call(...) = new(...).call

    def initialize(user:, name:, enabled:)
      @user = user
      @name = name.to_s
      @enabled = enabled
    end

    def call
      user_module = @user.user_modules.find_or_initialize_by(name: @name)
      user_module.enabled = @enabled
      user_module.save
      user_module
    end
  end
end
