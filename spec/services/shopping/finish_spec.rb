require "rails_helper"

RSpec.describe Shopping::Finish do
  let!(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice") }
  let(:day) { Date.current + 1 }
  let(:list) do
    MealPlans::AddProductEntry.call(user:, product: rice, grams: 200, planned_on: day, meal_type: "lunch")
    Shopping::Generate.call(user:, from: day, to: day).list
  end

  it "stocks ticked items, skips manual and unticked, closes the list" do
    Shopping::ToggleBought.call(user:, item_id: list.items.first.id, bought: true)
    manual = Shopping::AddItem.call(user:, list:, name: "Salt").item
    Shopping::ToggleBought.call(user:, item_id: manual.id, bought: true)
    result = described_class.call(user:, list:)
    expect([ result.added, result.skipped, list.reload.status ]).to eq([ 1, 1, "done" ])
    expect(user.pantry_items.sole.quantity).to eq(200)
    expect(described_class.call(user:, list:).error).to eq(:closed)
    expect(user.pantry_items.sole.quantity).to eq(200)
  end

  it "refuses other users and stays open when the pantry refuses" do
    other = create_user(email_address: "o@example.com")
    expect(described_class.call(user: other, list:).error).to eq(:list_not_found)
    expect(described_class.call(user: nil, list:).error).to eq(:user_required)
    Pantry::AddItem.call(user:, product: rice, grams: 999_900)
    list.items.first.update!(bought: true, quantity: 500)
    expect(described_class.call(user:, list:).error).to eq(:pantry_failed)
    expect(list.reload.status).to eq("open")
  end
end

RSpec.describe Shopping::SetPurchased do
  let!(:user) { create_user }
  let(:day) { Date.current + 1 }

  it "stocks the really bought amount, and regenerate counts it against the need" do
    cheese = create_product(owner: user, name: "Cheese")
    MealPlans::AddProductEntry.call(user:, product: cheese, grams: 60, planned_on: day, meal_type: "lunch")
    list = Shopping::Generate.call(user:, from: day, to: day).list
    item = list.items.first
    Shopping::ToggleBought.call(user:, item_id: item.id, bought: true)
    expect(described_class.call(user:, item_id: item.id, quantity: 120)).to be_success
    expect(described_class.call(user: create_user(email_address: "o@example.com"), item_id: item.id, quantity: 5).error).to eq(:not_found)
    expect(Shopping::Regenerate.call(user:, list:)).to be_success
    expect(list.items.where(bought: false).count).to eq(0)
    Shopping::Finish.call(user:, list:)
    expect(user.pantry_items.sole.quantity).to eq(120)
  end
end
