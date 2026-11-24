module Game
  # Pays finished quests of the day and week and takes the pay back when the data behind a quest went away (an entry was
  # removed). Safe to call any number of times: Award and Revoke are idempotent by key.
  class SyncQuests
    def self.call(...) = new(...).call

    def initialize(user:, date:)
      @user = user
      @date = date
    end

    def call
      Quests.for(@user, @date).each do |quest|
        if quest.done?
          Award.call(user: @user, kind: quest.kind, key: quest.key, date: @date)
        else
          Revoke.call(user: @user, key: quest.key)
        end
      end
    end
  end
end
