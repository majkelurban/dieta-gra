# One XP award. See Game::Award; never created directly.
class GameEvent < ApplicationRecord
  belongs_to :user

  validates :kind, inclusion: { in: ->(_) { Game::Rules::XP.keys.map(&:to_s) } }
  validates :key, presence: true, uniqueness: { scope: :user_id }
  validates :xp, numericality: { only_integer: true, greater_than: 0 }
  validates :occurred_on, presence: true
end
