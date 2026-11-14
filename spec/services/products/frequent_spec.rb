require "rails_helper"

RSpec.describe Products::Frequent do
  let!(:user) { create_user }

  def log(product, times) = times.times { FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "snack") }

  it "lists products used at least twice, most used first, only visible ones" do
    a = create_product(owner: user, name: "A")
    b = create_product(owner: user, name: "B")
    c = create_product(owner: user, name: "C")
    log(a, 2)
    log(b, 3)
    log(c, 1)
    expect(described_class.call(user:).map(&:name)).to eq(%w[B A])
    b.update!(owner_user_id: create_user(email_address: "o@example.com").id)
    expect(described_class.call(user:).map(&:name)).to eq(%w[A])
  end

  it "is empty without a user and respects the limit" do
    expect(described_class.call(user: nil)).to eq([])
    6.times { |i| log(create_product(owner: user, name: "P#{i}"), 2) }
    expect(described_class.call(user:, limit: 99).size).to eq(5)
    expect(described_class.call(user:, limit: 2).size).to eq(2)
  end
end
