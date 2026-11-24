require "rails_helper"

RSpec.describe "XP from real actions" do
  let(:user) { create_user }
  # Quests pay on top of single actions (see quests_spec), so these examples count the action XP only.
  let(:xp) { -> { user.game_events.where.not(kind: %w[quest_daily quest_weekly]).sum(:xp) } }

  it "pays a product and takes it back when the entry is removed" do
    product = create_product(owner: nil)
    entry = FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "lunch").entry
    expect(xp.call).to eq(5)
    FoodLog::RemoveEntry.call(user:, entry:)
    expect(xp.call).to eq(0)
  end

  it "pays a recipe meal eaten from the plan and revokes it on undo" do
    recipe = create_recipe(author: user)
    add_ingredient(recipe:, product: create_product)
    plan = create_plan_entry(user:, recipe:)
    MealPlans::MarkEaten.call(user:, entry: plan)
    expect(xp.call).to eq(10)
    MealPlans::UnmarkEaten.call(user:, entry: plan.reload)
    expect(xp.call).to eq(0)
  end

  it "pays 10 XP for half of the steps goal and 20 for all of it, and recounts down" do
    user.user_goal.update!(steps_goal: 10_000)
    Steps::Record.call(user:, steps: 2000)
    expect(xp.call).to eq(0)
    Steps::Record.call(user:, steps: 5000)
    expect(xp.call).to eq(10)
    Steps::Record.call(user:, steps: 10_000)
    expect(xp.call).to eq(20)
    Steps::Record.call(user:, steps: 3000)
    expect(xp.call).to eq(0)
  end

  it "pays a body measurement once per day" do
    Measurements::Record.call(user:, weight_kg: "80")
    Measurements::Record.call(user:, weight_kg: "79,5")
    expect(xp.call).to eq(10)
  end

  it "never breaks the action when the game fails" do
    allow(Game::Award).to receive(:call).and_raise("boom")
    expect(Steps::Record.call(user:, steps: 9000)).to be_success
  end
end
