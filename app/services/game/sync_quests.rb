module Game
  # Pays finished quests of the day and week and takes the pay back when the data behind a quest went away (an entry was
  # removed) or the quest itself is gone (goal mode changed, supplement archived, training days cleared). Safe to call any
  # number of times: Award and Revoke are idempotent by key. Existing events are loaded once to keep the query count low.
  class SyncQuests
    def self.call(...) = new(...).call

    def initialize(user:, date:)
      @user = user
      @date = date
    end

    def call
      quests = Quests.for(@user, @date)
      existing = @user.game_events.where("key LIKE ? OR key LIKE ?", "quest:daily:#{@date}:%", "quest:weekly:#{@date.beginning_of_week}:%").index_by(&:key)
      quests.each do |quest|
        had = existing.delete(quest.key)
        if quest.done?
          Award.call(user: @user, kind: quest.kind, key: quest.key, date: @date) unless had
        elsif had
          Revoke.call(user: @user, key: quest.key)
        end
      end
      existing.each_key { |key| Revoke.call(user: @user, key:) }
    end
  end
end
