module Workouts
  # The user's open workout, or a new empty one for today.
  class Start
    def self.call(user:)
      Current.call(user:) || user.workouts.create!(performed_on: FoodLog::Entries.today_for(user), started_at: Time.current)
    rescue ActiveRecord::RecordNotUnique
      retry
    end
  end
end
