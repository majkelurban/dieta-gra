# A badge the user has earned. Only earned badges are stored; the catalogue lives in Game::Achievements. Never revoked.
class UserAchievement < ApplicationRecord
  belongs_to :user, inverse_of: :achievements

  validates :slug, presence: true, length: { maximum: 64 }, uniqueness: { scope: :user_id }
  validates :slug, inclusion: { in: ->(_) { Game::Achievements::BY_SLUG.keys } }
  validates :earned_on, presence: true
end
