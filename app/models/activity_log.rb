# One timed sport entry of a day (several per day are fine). kcal is never stored: Energy::DailyBurn computes it.
class ActivityLog < ApplicationRecord
  belongs_to :user, inverse_of: :activity_logs

  validates :sport, inclusion: { in: ->(_) { Energy::Sports::MET.keys } }
  validates :minutes, numericality: { only_integer: true, in: 1..1440 }
  validates :performed_on, presence: true
end
