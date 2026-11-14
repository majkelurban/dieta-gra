# A shopping list for a date range of the plan. Business rules live in Shopping:: services.
class ShoppingList < ApplicationRecord
  STATUSES = %w[open done].freeze

  belongs_to :user, inverse_of: :shopping_lists
  has_many :items, -> { order(:position, :id) }, class_name: "ShoppingListItem", dependent: :destroy, inverse_of: :shopping_list

  normalizes :name, with: ->(n) { n.squish }

  validates :name, presence: true, length: { maximum: 255 }
  validates :status, inclusion: { in: STATUSES }
  validates :from_date, :to_date, presence: true
  validate :range_in_order

  def open? = status == "open"

  private

  def range_in_order
    errors.add(:to_date, :invalid) if from_date && to_date && to_date < from_date
  end
end
