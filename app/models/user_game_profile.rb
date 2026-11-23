# Cached XP total and level of a user (Game::Recalculate) and the sound/vibration switches.
class UserGameProfile < ApplicationRecord
  belongs_to :user, inverse_of: :game_profile

  validates :xp_total, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :level, inclusion: { in: 1..Game::Level::MAX }
end
