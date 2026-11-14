require "rails_helper"

RSpec.describe Shopping::Generate do
  let!(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice", kcal_100g: 100) }
  let(:day) { Date.current + 1 }

  def plan(product, grams, date = day) = MealPlans::AddProductEntry.call(user:, product:, grams:, planned_on: date, meal_type: "lunch").entry

  it "lists what the plan needs minus the pantry, rounded up to a package, with its sources" do
    entry = plan(rice, 300)
    rice.packages.create!(name: "bag", grams: 500)
    Pantry::AddItem.call(user:, product: rice, grams: 100)
    result = described_class.call(user:, from: day, to: day)
    item = result.list.items.sole
    expect(item.quantity).to eq(500)
    expect(item.sources.map(&:meal_plan_entry)).to eq([ entry ])
  end

  it "buys the exact amount when there is no package and nothing when the pantry covers it" do
    plan(rice, 250)
    expect(described_class.call(user:, from: day, to: day).list.items.sole.quantity).to eq(250)
    Pantry::AddItem.call(user:, product: rice, grams: 1000)
    expect(described_class.call(user:, from: day, to: day).error).to eq(:nothing_to_buy)
  end

  it "ignores eaten meals and days outside the range, and validates the range" do
    entry = plan(rice, 100)
    plan(rice, 100, day + 5)
    MealPlans::MarkEaten.call(user:, entry:, now: Time.current) rescue nil
    expect(described_class.call(user:, from: day, to: day - 1).error).to eq(:invalid_range)
    expect(described_class.call(user:, from: day, to: day + 40).error).to eq(:too_long)
    expect(described_class.call(user: nil, from: day, to: day).error).to eq(:user_required)
    expect(described_class.call(user:, from: day + 2, to: day + 3).error).to eq(:nothing_to_buy)
  end

  it "counts pieces for products counted in pieces" do
    egg = create_product(owner: user, name: "Egg", counted_in_pieces: true, grams_per_piece: 60)
    plan(egg, 130)
    item = described_class.call(user:, from: day, to: day).list.items.sole
    expect([ item.quantity, item.unit ]).to eq([ 3, "piece" ])
  end

  it "does not count stock reserved for meals outside the range" do
    plan(rice, 100)
    later = plan(rice, 100, day + 10)
    item = Pantry::AddItem.call(user:, product: rice, grams: 100).item
    PantryAllocation.create!(pantry_item: item, meal_plan_entry: later, quantity: 100)
    expect(described_class.call(user:, from: day, to: day).list.items.sole.quantity).to eq(100)
  end
end

RSpec.describe "Shopping item services" do
  let!(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice") }
  let(:day) { Date.current + 1 }

  def generate
    MealPlans::AddProductEntry.call(user:, product: rice, grams: 200, planned_on: day, meal_type: "lunch")
    Shopping::Generate.call(user:, from: day, to: day).list
  end

  it "adds manual items, toggles bought, and refuses other users and closed lists" do
    list = generate
    added = Shopping::AddItem.call(user:, list:, name: "  Salt ")
    expect(added.item.name).to eq("Salt")
    expect(Shopping::AddItem.call(user:, list:, name: " ").error).to eq(:invalid)
    expect(Shopping::ToggleBought.call(user:, item_id: added.item.id).item.bought).to be(true)
    other = create_user(email_address: "o@example.com")
    expect(Shopping::ToggleBought.call(user: other, item_id: added.item.id).error).to eq(:not_found)
    expect(Shopping::AddItem.call(user: other, list:, name: "x").error).to eq(:list_not_found)
    list.update!(status: "done")
    expect(Shopping::ToggleBought.call(user:, item_id: added.item.id).error).to eq(:closed)
    expect(Shopping::AddItem.call(user:, list:, name: "x").error).to eq(:closed)
  end

  it "regenerates: keeps manual and bought items, picks up new meals, does not duplicate" do
    list = generate
    manual = Shopping::AddItem.call(user:, list:, name: "Salt").item
    planned = list.items.find_by(product: rice)
    Shopping::ToggleBought.call(user:, item_id: planned.id, bought: true)
    MealPlans::AddProductEntry.call(user:, product: rice, grams: 300, planned_on: day, meal_type: "dinner")
    result = Shopping::Regenerate.call(user:, list:)
    expect(result).to be_success
    expect(list.items.reload.map(&:name)).to include("Salt")
    expect(list.items.find(manual.id)).to be_present
    expect(list.items.find(planned.id).bought).to be(true)
    expect(list.items.where(bought: false, manual: false).sole.quantity).to eq(300)
  end
end
