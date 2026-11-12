require "rails_helper"

RSpec.describe Products::Recent do
  let!(:user) { create_user }
  let!(:a) { create_product(owner: nil, name: "A") }
  let!(:b) { create_product(owner: nil, name: "B") }

  def log(product) = FoodLog::LogProduct.call(user:, product:, grams: BigDecimal("100"), meal_type: "snack")

  it "lists each product once, newest first" do
    log(a)
    log(b)
    log(a)
    expect(described_class.call(user:)).to eq([ a, b ])
  end

  it "skips products that are no longer visible and honours the limit" do
    private_one = create_product(owner: user, name: "P")
    log(private_one)
    log(a)
    private_one.update_columns(owner_user_id: create_user(email_address: "x@example.com").id)
    expect(described_class.call(user:)).to eq([ a ])
    expect(described_class.call(user:, limit: 0).size).to eq(1)
    expect(described_class.call(user: nil)).to eq([])
  end

  it "ignores recipe entries" do
    expect(described_class.call(user:)).to eq([])
  end
end
