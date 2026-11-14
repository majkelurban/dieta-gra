require "rails_helper"

RSpec.describe Pantry::Overview do
  let!(:user) { create_user }

  def stock(name, date, grams = 100) = Pantry::AddItem.call(user:, product: create_product(owner: user, name:), grams:, expires_on: date).item

  it "orders by expiry (no date last) and classifies the status" do
    stock("Zeta", nil)
    stock("Old", Date.current - 1)
    stock("Soon", Date.current + 3)
    stock("Later", Date.current + 4)
    rows = described_class.call(user:).rows
    expect(rows.map { _1.item.product.name }).to eq(%w[Old Soon Later Zeta])
    expect(rows.map(&:status)).to eq(%i[expired soon ok none])
  end

  it "is empty for another user and refuses no user" do
    stock("Rice", nil)
    expect(described_class.call(user: create_user(email_address: "o@example.com")).rows).to be_empty
    expect(described_class.call(user: nil).error).to eq(:user_required)
  end
end
