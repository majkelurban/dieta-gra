# One boss of the user's goal. Built and defeated only by Game::Bosses.
class GameBoss < ApplicationRecord
  belongs_to :user

  scope :alive, -> { where(defeated_on: nil) }
  scope :defeated, -> { where.not(defeated_on: nil) }

  def defeated? = defeated_on.present?

  # 0..100: how much of the boss is left, given the best value so far.
  def life_percent(best)
    span = (from_value - to_value).abs
    return 0 if span.zero?

    done = mode == "lose" ? from_value - best : best - from_value
    (100 - (done / span * 100)).clamp(0, 100).round
  end
end
