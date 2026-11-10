class UserModule < ApplicationRecord
  NAMES = %w[supplements training gamification].freeze

  belongs_to :user, inverse_of: :user_modules

  validates :name, inclusion: { in: NAMES }, uniqueness: { scope: :user_id }
  validates :enabled, inclusion: { in: [ true, false ] }
end
