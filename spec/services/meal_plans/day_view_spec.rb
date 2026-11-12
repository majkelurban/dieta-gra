require "rails_helper"

RSpec.describe MealPlans::DayView do
  let(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100, protein_100g: 10, fat_100g: 2, carbs_100g: 10) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }

  it "fails without a user and on a bad date" do
    expect(described_class.call(user: nil).error).to eq(:user_required)
    expect(described_class.call(user:, date: "nope").error).to eq(:invalid_date)
  end

  it "defaults to today and always returns the four slots in order" do
    result = described_class.call(user:)
    expect(result.date).to eq(today)
    expect(result.slots.keys).to eq(Recipe::MEAL_TYPES)
    expect(result.slots.values).to all(be_empty)
    expect(result.planned.kcal).to eq(0)
  end

  it "scales a planned entry to its target and sums what is still planned" do
    create_plan_entry(user:, recipe:, target_kcal: 400)
    result = described_class.call(user:)
    item = result.slots["lunch"].first
    expect(item.macros.kcal).to be_within(10).of(400)
    expect(result.planned.kcal).to eq(item.macros.kcal)
  end

  it "uses the recipe as stored when there is no target" do
    create_plan_entry(user:, recipe:)
    expect(described_class.call(user:).slots["lunch"].first.macros.kcal).to eq(200)
  end

  it "uses the logged snapshot for an eaten entry and leaves it out of planned" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    MealPlans::MarkEaten.call(user:, entry:)
    result = described_class.call(user:)
    item = result.slots["lunch"].first
    expect(item).to be_eaten
    expect(item.macros.kcal).to eq(entry.reload.food_log_entry.kcal)
    expect(result.planned.kcal).to eq(0)
    expect(result.eaten.totals.kcal).to eq(item.macros.kcal)
  end

  it "gives nil macros for a recipe that cannot be calculated" do
    empty = create_recipe(author: user, name: "Empty")
    create_plan_entry(user:, recipe: empty)
    result = described_class.call(user:)
    expect(result.slots["lunch"].first.macros).to be_nil
    expect(result.planned.kcal).to eq(0)
  end

  it "shows only the requested day and only the user's entries" do
    create_plan_entry(user:, recipe:, planned_on: today + 1)
    create_plan_entry(user: create_user(email_address: "other@example.com"), recipe:)
    expect(described_class.call(user:).slots["lunch"]).to be_empty
    expect(described_class.call(user:, date: (today + 1).iso8601).slots["lunch"].size).to eq(1)
  end

  it "knows whether the day is in the future" do
    expect(described_class.call(user:, date: today + 1).future?).to be(true)
    expect(described_class.call(user:, date: today).future?).to be(false)
  end

  it "does not query per entry (ingredients and products are preloaded)" do
    3.times { |i| create_plan_entry(user:, recipe:, meal_type: Recipe::MEAL_TYPES[i], target_kcal: 400) }
    one = count_queries { described_class.call(user:) }
    3.times { |i| create_plan_entry(user:, recipe:, meal_type: Recipe::MEAL_TYPES[i], target_kcal: 500, position: 1) }
    expect(count_queries { described_class.call(user:) }).to eq(one)
  end

  it "keeps the eaten snapshot after the recipe is edited" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    MealPlans::MarkEaten.call(user:, entry:)
    before = described_class.call(user:).slots["lunch"].first.macros.kcal
    recipe.ingredients.first.update!(grams: 1)
    expect(described_class.call(user:).slots["lunch"].first.macros.kcal).to eq(before)
  end

  it "rejects dates outside the viewable range" do
    expect(described_class.call(user:, date: "1999-12-31").error).to eq(:invalid_date)
    expect(described_class.call(user:, date: (today + 400).iso8601).error).to eq(:invalid_date)
  end

  def count_queries(&)
    n = 0
    counter = ->(*, payload) { n += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    n
  end
end
