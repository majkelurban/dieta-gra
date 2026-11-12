require "rails_helper"

RSpec.describe MealPlans::UnmarkEaten do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let(:entry) { create_plan_entry(user:, recipe:, target_kcal: 400) }

  before { MealPlans::MarkEaten.call(user:, entry:) }

  it "plans the entry again and deletes its log entry" do
    expect { described_class.call(user:, entry:) }.to change(FoodLogEntry, :count).by(-1)
    expect(entry.reload).not_to be_eaten
    expect(FoodLog::DailySummary.call(user:).totals.kcal).to eq(0)
  end

  it "can be eaten again afterwards" do
    described_class.call(user:, entry:)
    expect(MealPlans::MarkEaten.call(user:, entry: entry.reload)).to be_success
  end

  it "fails for an entry that is not eaten, for a foreign entry and without a user" do
    described_class.call(user:, entry:)
    expect(described_class.call(user:, entry: entry.reload)).not_to be_success
    expect(described_class.call(user: create_user(email_address: "o@example.com"), entry:)).not_to be_success
    expect(described_class.call(user: nil, entry:)).not_to be_success
  end

  it "does not touch the pantry stock" do
    item = PantryItem.create!(user:, product:, quantity: 1000, unit: "g")
    other = create_plan_entry(user:, recipe:, target_kcal: 400, planned_on: user_today(user), meal_type: "dinner")
    MealPlans::MarkEaten.call(user:, entry: other)
    after_eating = item.reload.quantity
    described_class.call(user:, entry: other)
    expect(item.reload.quantity).to eq(after_eating)
  end
end
