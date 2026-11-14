module Users
  # Admin changes a role. An admin cannot demote themselves (the app must never end up without an admin).
  class SetRole
    Result = Data.define(:user, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(actor:, user:, role:)
      @actor = actor
      @user = user
      @role = role.to_s
    end

    def call
      return Result.new(@user, :forbidden) unless @actor&.admin?
      return Result.new(@user, :bad_role) unless User::ROLES.include?(@role)
      return Result.new(@user, :self_demote) if @actor.id == @user.id && @role != "admin"

      @user.update!(role: @role)
      Result.new(@user, nil)
    end
  end
end
