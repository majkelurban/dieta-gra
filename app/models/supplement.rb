# A supplement on the user's checklist, optionally with a stock (units left) so we can say how many days it lasts.
# Business rules live in Supplements:: services. `stock` nil = stock not tracked (no warnings).
class Supplement < ApplicationRecord
  TIMES = %w[morning noon evening].freeze

  belongs_to :user, inverse_of: :supplements
  has_many :logs, class_name: "SupplementLog", dependent: :destroy, inverse_of: :supplement

  normalizes :name, with: ->(n) { n.squish }
  normalizes :dose, with: ->(d) { d.squish.presence }

  validates :name, presence: true, length: { maximum: 255 }, uniqueness: { scope: :user_id, case_sensitive: false, conditions: -> { where(active: true) } }
  validates :dose, length: { maximum: 100 }, allow_nil: true
  before_validation { self.units_per_day = TIMES.sum { |t| units_for(t) } }

  TIMES.each do |t|
    validates :"#{t}_units", numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  end
  validates :stock, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100_000 }, allow_nil: true
  validates :reorder_days, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 365 }

  scope :active, -> { where(active: true) }

  # Whole days the stock lasts at the daily dose (nil when the stock is not tracked).
  def days_left = stock && units_per_day.positive? ? (stock / units_per_day).floor : nil

  # Units to take in one slot ("morning", "noon" or "evening"); 0 means nothing is taken then.
  def units_for(slot) = public_send(:"#{slot}_units").to_d

  def slots = TIMES.select { units_for(_1).positive? }

  def low? = active && !days_left.nil? && days_left <= reorder_days
end
