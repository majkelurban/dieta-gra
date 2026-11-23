module Game
  # Takes back the XP of one event (the meal was un-eaten, the tick removed). Works even when the module is off.
  # Returns the XP taken back (0 when there was no such event).
  class Revoke
    def self.call(...) = new(...).call

    def initialize(user:, key:)
      @user = user
      @key = key
    end

    def call
      event = @user&.game_events&.find_by(key: @key)
      return 0 if event.nil?

      GameEvent.transaction(requires_new: true) do
        event.destroy!
        Recalculate.call(user: @user)
      end
      event.xp
    end
  end
end
