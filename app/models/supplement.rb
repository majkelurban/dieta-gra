# A supplement on the user's checklist, optionally with a stock (units left) so we can say how many days it lasts.
# Business rules live in Supplements:: services. `stock` nil = stock not tracked (no warnings).
class Supplement < ApplicationRecord
  TIMES = %w[morning noon evening any].freeze

  belongs_to :user, inverse_of: :supplements
  has_many :logs, class_name: "SupplementLog", dependent: :destroy, inverse_of: :supplement

  normalizes :name, with: ->(n) { n.squish }
  normalizes :dose, with: ->(d) { d.squish.presence }

  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { scope: :user_id, case_sensitive: false, conditions: -> { where(active: true) } }
  validates :dose, length: { maximum: 100 }, allow_nil: true
  validates :time_of_day, inclusion: { in: TIMES }
  validates :units_per_day, numericality: { greater_than: 0, less_than_or_equal_to: 100 }
  validates :stock, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100_000 }, allow_nil: true
  validates :reorder_days, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 365 }

  scope :active, -> { where(active: true) }

  # Whole days the stock lasts at the daily dose (nil when the stock is not tracked).
  def days_left = stock && (stock / units_per_day).floor

  def low? = active && !days_left.nil? && days_left <= reorder_days
end
