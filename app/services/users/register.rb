module Users
  # Creates a user together with everything a new account needs: default goals
  # and the default set of modules. All-or-nothing: if any step fails, nothing is saved.
  class Register
    Result = Data.define(:user, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(email_address:, password:, display_name:, **attributes)
      @attributes = attributes.merge(email_address:, password:, display_name:)
    end

    def call
      user = User.new(@attributes)
      ActiveRecord::Base.transaction do
        user.save!
        user.create_user_goal!
        UserModule::NAMES.each { |name| user.user_modules.create!(name:, enabled: true) }
      end
      Result.new(user:, success: true)
    rescue ActiveRecord::RecordInvalid
      Result.new(user:, success: false)
    end
  end
end
