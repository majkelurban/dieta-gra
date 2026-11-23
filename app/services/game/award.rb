module Game
  # Gives XP for something that happened. Idempotent by `key`: awarding the same key again changes nothing, unless `xp`
  # differs, then the event is updated (that is how the steps award grows from 10 to 20). An `xp` of 0 takes the event back.
  # Does nothing when the user has the gamification module off, and skips an event past the daily cap of its kind.
  # Returns the XP change (0 when nothing happened). Remembers what the request gained in Current, so the next page can
  # show the "+10 XP" toast.
  class Award
    def self.call(...) = new(...).call

    def initialize(user:, kind:, key:, date:, xp: nil)
      @user = user
      @kind = kind.to_sym
      @key = key
      @date = date
      @xp = xp || Rules::XP.fetch(@kind)
    end

    def call
      return 0 unless @user&.module_enabled?(:gamification)
      return -Revoke.call(user: @user, key: @key) if @xp.zero?

      before = @user.reload_game_profile&.level || 1
      delta = 0
      GameEvent.transaction(requires_new: true) do
        event = @user.game_events.find_by(key: @key)
        if event
          delta = @xp - event.xp
          event.update!(xp: @xp) unless delta.zero?
        elsif !capped?
          @user.game_events.create!(kind: @kind.to_s, key: @key, xp: @xp, occurred_on: @date)
          delta = @xp
        end
        remember(Recalculate.call(user: @user), before, delta) unless delta.zero?
      end
      delta
    rescue ActiveRecord::RecordNotUnique
      0
    end

    private

    def capped?
      cap = Rules::DAILY_CAP[@kind]
      cap && @user.game_events.where(kind: @kind.to_s, occurred_on: @date).count >= cap
    end

    def remember(profile, before, delta)
      return unless delta.positive?

      Current.xp_gained = Current.xp_gained.to_i + delta
      Current.level_up = profile.level if profile.level > before
    end
  end
end
