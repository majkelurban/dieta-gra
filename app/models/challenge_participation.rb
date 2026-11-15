class ChallengeParticipation < ApplicationRecord
  belongs_to :user
  belongs_to :challenge, inverse_of: :participations

  def finished? = finished_at.present?
end
