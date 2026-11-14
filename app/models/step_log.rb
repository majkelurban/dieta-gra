# Steps walked on one day. `source` is manual (typed in) or import (from a phone, later).
class StepLog < ApplicationRecord
  SOURCES = %w[manual import].freeze

  belongs_to :user, inverse_of: :step_logs

  validates :logged_on, presence: true, uniqueness: { scope: :user_id }
  validates :steps, numericality: { only_integer: true, in: 0..200_000 }
  validates :source, inclusion: { in: SOURCES }
end
