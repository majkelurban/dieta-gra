class User < ApplicationRecord
  ROLES = %w[user creator admin].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_one :user_goal, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :display_name, with: ->(n) { n.strip }

  validates :email_address, presence: true, uniqueness: true
  validates :display_name, presence: true
  validates :role, inclusion: { in: ROLES }
  validates :time_zone, inclusion: { in: ActiveSupport::TimeZone.all.map { |z| z.tzinfo.name }.uniq }

  after_create :create_user_goal!

  ROLES.each do |name|
    define_method(:"#{name}?") { role == name }
  end
end
