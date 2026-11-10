module Users
  # Creates a user together with everything a new account needs: default goals
  # and the default set of modules. All-or-nothing: if any step fails, nothing is saved.
  #
  # Only public signup attributes are accepted on purpose. `role` is not among them,
  # so a controller cannot escalate privileges by forwarding params. Accounts with a
  # different role must be created through a separate, explicit path.
  #
  # Returns a Result. Validation failures and a duplicate email (even under a race)
  # give a failed Result with errors on `user`. Infrastructure errors (connection
  # loss etc.) are not rescued.
  class Register
    Result = Data.define(:user, :success) do
      def success? = success
    end

    def self.call(...) = new(...).call

    def initialize(email_address:, password:, display_name:, time_zone: nil)
      @attributes = { email_address:, password:, display_name:, time_zone: }.compact
    end

    def call
      user = User.new(@attributes)
      ActiveRecord::Base.transaction do
        user.save!
        user.create_user_goal!
        UserModule::NAMES.each { |name| user.user_modules.create!(name:, enabled: true) }
      end
      Result.new(user:, success: true)
    rescue ActiveRecord::RecordInvalid => e
      user.errors.add(:base, e.message) if user.errors.empty?
      Result.new(user:, success: false)
    rescue ActiveRecord::RecordNotUnique
      user.errors.add(:email_address, :taken)
      Result.new(user:, success: false)
    end
  end
end
