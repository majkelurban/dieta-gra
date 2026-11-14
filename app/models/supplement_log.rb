# One "taken" tick of a supplement on a day. `amount` is what was really taken off the stock (never more than was left).
class SupplementLog < ApplicationRecord
  belongs_to :user
  belongs_to :supplement, inverse_of: :logs

  validates :taken_on, presence: true
  validates :taken_on, uniqueness: { scope: :supplement_id }
end
