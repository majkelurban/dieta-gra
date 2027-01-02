# One "taken" tick of a supplement in one slot of a day. `amount` is what was really taken off the stock (never more than was left).
class SupplementLog < ApplicationRecord
  belongs_to :user
  belongs_to :supplement, inverse_of: :logs

  validates :taken_on, presence: true
  validates :slot, inclusion: { in: Supplement::TIMES }
  validates :taken_on, uniqueness: { scope: %i[supplement_id slot] }
end
