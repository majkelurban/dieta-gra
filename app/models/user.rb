class User < ApplicationRecord
  ROLES = %w[user creator admin].freeze

  has_secure_password
  MIN_PASSWORD_LENGTH = 10

  def onboarded? = onboarded_at.present?
  has_many :sessions, dependent: :destroy
  has_one :user_goal, dependent: :destroy, inverse_of: :user
  has_many :user_modules, dependent: :destroy, inverse_of: :user
  has_many :game_events, dependent: :destroy
  has_many :game_bosses, dependent: :destroy
  has_many :achievements, class_name: "UserAchievement", dependent: :destroy, inverse_of: :user
  has_one :game_profile, class_name: "UserGameProfile", dependent: :destroy, inverse_of: :user
  has_many :pantry_items, dependent: :destroy, inverse_of: :user
  has_many :supplements, dependent: :destroy, inverse_of: :user
  has_many :supplement_logs, dependent: :destroy
  has_many :step_logs, dependent: :destroy, inverse_of: :user
  has_many :body_measurements, dependent: :destroy, inverse_of: :user
  has_many :shopping_lists, dependent: :destroy, inverse_of: :user
  has_many :meal_plan_entries, dependent: :destroy, inverse_of: :user
  has_many :food_log_entries, dependent: :destroy, inverse_of: :user
  has_many :recipe_ratings, dependent: :destroy, inverse_of: :user
  has_many :creator_plan_followings, dependent: :destroy
  has_many :challenges, foreign_key: :author_id, dependent: :destroy, inverse_of: :author
  has_many :challenge_participations, dependent: :destroy
  has_many :creator_plans, foreign_key: :author_id, dependent: :destroy, inverse_of: :author
  has_many :recipes, foreign_key: :author_id, dependent: :destroy, inverse_of: :author
  has_many :product_variants, foreign_key: :owner_user_id, dependent: :destroy, inverse_of: :owner_user
  has_many :workout_templates, dependent: :destroy, inverse_of: :user
  has_many :product_piece_suggestions, dependent: :destroy
  has_many :exercise_records, dependent: :destroy
  has_many :workouts, dependent: :destroy, inverse_of: :user
  has_many :activity_logs, dependent: :destroy, inverse_of: :user
  has_many :exercises, foreign_key: :owner_user_id, dependent: :destroy, inverse_of: :owner_user
  has_many :products, foreign_key: :owner_user_id, dependent: :destroy, inverse_of: :owner_user

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :display_name, with: ->(n) { n.strip }

  validates :email_address, presence: true, uniqueness: true
  validates :display_name, presence: true
  validates :role, inclusion: { in: ROLES }
  validates :time_zone, inclusion: { in: ActiveSupport::TimeZone.all.map { |z| z.tzinfo.name }.uniq }

  ROLES.each do |name|
    define_method(:"#{name}?") { role == name }
  end

  # Creators and admins may publish recipes and mark them as dietitian-made.
  def can_publish_recipes? = creator? || admin?
  def can_edit_catalog? = creator? || admin?

  def module_enabled?(name)
    user_modules.exists?(name: name.to_s, enabled: true)
  end
end
