require "rails_helper"

RSpec.describe MealPlans::Overdue do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl").tap { add_ingredient(recipe: _1, product:, grams: 200) } }

  it "fails without a user" do
    expect(described_class.call(user: nil).error).to eq(:user_required)
  end

  it "lists uneaten entries from earlier days, oldest first, and ignores today, the future and eaten ones" do
    old = create_plan_entry(user:, recipe:, planned_on: today - 3)
    newer = create_plan_entry(user:, recipe:, planned_on: today - 1)
    create_plan_entry(user:, recipe:, planned_on: today)
    create_plan_entry(user:, recipe:, planned_on: today + 1)
    eaten = create_plan_entry(user:, recipe:, planned_on: today - 2, target_kcal: 400)
    FoodLogEntry.create!(user:, kind: "recipe", name: "x", meal_type: "lunch", eaten_on: today - 2, grams: 100, kcal: 1, protein: 0, fat: 0, carbs: 0, fiber: 0).then { eaten.update!(food_log_entry: _1) }
    result = described_class.call(user:)
    expect(result.entries).to eq([ old, newer ])
    expect(result.total).to eq(2)
    expect(result).to be_any
  end

  it "does not show other users' entries" do
    other = create_user(email_address: "o@example.com")
    create_plan_entry(user: other, recipe: create_recipe(author: other, name: "X"), planned_on: today - 1)
    expect(described_class.call(user:)).not_to be_any
  end

  it "caps the list but reports the real total" do
    stub_const("MealPlans::Overdue::MAX", 2)
    3.times { |i| create_plan_entry(user:, recipe:, planned_on: today - 1 - i) }
    result = described_class.call(user:)
    expect(result.entries.size).to eq(2)
    expect(result.total).to eq(3)
  end

  it "follows the user's time zone at the day boundary" do
    user.update!(time_zone: "Pacific/Auckland")
    travel_to Time.utc(2026, 11, 12, 23, 30) do # already 13 November in Auckland
      yesterday = create_plan_entry(user:, recipe:, planned_on: Date.new(2026, 11, 12))
      create_plan_entry(user:, recipe:, planned_on: Date.new(2026, 11, 13))
      expect(described_class.call(user:).entries).to eq([ yesterday ])
    end
  end
end
