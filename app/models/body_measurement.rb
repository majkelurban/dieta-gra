# One day's body measurements of a user (weight, body fat, circumferences). All columns optional, at least one filled.
class BodyMeasurement < ApplicationRecord
  CIRCUMFERENCES = %i[neck_cm shoulders_cm chest_cm waist_cm belly_cm hips_cm left_arm_cm right_arm_cm left_thigh_cm right_thigh_cm left_calf_cm right_calf_cm].freeze
  FIELDS = (%i[weight_kg body_fat_pct] + CIRCUMFERENCES).freeze
  RANGES = FIELDS.to_h { |f| [ f, f == :weight_kg ? (20..400) : (f == :body_fat_pct ? (2..70) : (10..300)) ] }.freeze
  SUMMARY = %i[weight_kg waist_cm belly_cm hips_cm left_arm_cm].freeze

  belongs_to :user, inverse_of: :body_measurements

  validates :measured_on, presence: true, uniqueness: { scope: :user_id }
  FIELDS.each { |f| validates f, numericality: { in: RANGES[f] }, allow_nil: true }
  validate :something_filled

  private

  def something_filled
    errors.add(:base, :blank) if FIELDS.all? { self[_1].nil? }
  end
end
