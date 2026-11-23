module Game
  # Rebuilds the cached profile (xp_total, level) from the user's events. Returns the profile.
  class Recalculate
    def self.call(...) = new(...).call

    def initialize(user:)
      @user = user
    end

    def call
      profile = UserGameProfile.create_or_find_by!(user_id: @user.id)
      profile.with_lock do
        total = @user.game_events.sum(:xp)
        profile.update!(xp_total: total, level: Level.for_xp(total))
      end
      profile
    end
  end
end
