class ShoppingListItem < ApplicationRecord
  UNITS = %w[g piece].freeze

  belongs_to :shopping_list, inverse_of: :items
  belongs_to :product, optional: true
  has_many :sources, class_name: "ShoppingListItemSource", dependent: :destroy, inverse_of: :item

  # What was really bought; falls back to the planned amount.
  def purchased_quantity = bought_quantity || quantity

  normalizes :name, with: ->(n) { n.squish }

  validates :name, presence: true, length: { maximum: 255 }
  validates :unit, inclusion: { in: UNITS }
  validates :bought_quantity, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 1_000_000 }, allow_nil: true
  validates :quantity, numericality: { greater_than: 0, less_than_or_equal_to: 1_000_000 }, allow_nil: true
end
