require "rails_helper"

RSpec.describe "Plan-only recipes" do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:buyer) { create_user(email_address: "b@example.com") }
  let!(:stranger) { create_user(email_address: "s@example.com") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:recipe) do
    r = Recipes::Create.call(user: creator, name: "Secret bowl", meal_type: "lunch", batch_servings: 1).recipe
    Recipes::AddIngredient.call(user: creator, recipe: r, product: rice, grams: 100)
    r
  end
  let!(:plan) do
    pl = CreatorPlans::Save.call(user: creator, name: "Cut", days_count: 3).plan
    CreatorPlans::AddEntry.call(user: creator, plan: pl, recipe_id: recipe.id, day_index: 1, meal_type: "lunch")
    pl
  end

  before do
    expect(Recipes::Publish.call(user: creator, recipe:, visibility: "plan_only")).to be_success
    expect(CreatorPlans::SetVisibility.call(user: creator, plan:, public: true)).to be_success
  end

  it "is hidden from everybody except the author until a plan with it is taken" do
    expect(Recipe.visible_to(buyer)).not_to include(recipe)
    expect(Recipe.visible_to(stranger)).not_to include(recipe)
    expect(Recipe.visible_to(nil)).not_to include(recipe)
    expect(Recipe.visible_to(creator)).to include(recipe)
  end

  it "becomes visible (and plannable) for the person who takes the plan, not for others" do
    res = MealPlans::ApplyCreatorPlan.call(user: buyer, plan:, from: Date.current + 1)
    expect(res).to be_success
    expect(res.entries.size).to eq(1)
    expect(Recipe.visible_to(buyer)).to include(recipe)
    expect(Recipe.visible_to(stranger)).not_to include(recipe)
    expect(MealPlans::AddEntry.call(user: stranger, recipe:, planned_on: Date.current + 1, meal_type: "lunch")).not_to be_success
  end

  it "a plan-only recipe cannot go into a public plan unless it is published as plan-only/public (private blocks it)" do
    Recipes::Unpublish.call(user: creator, recipe:)
    expect(CreatorPlans::SetVisibility.call(user: creator, plan:, public: true).error).to eq(:recipe_private)
  end

  it "rejects unknown visibility and non-creators" do
    expect(Recipes::Publish.call(user: creator, recipe:, visibility: "x").error).to eq(:invalid)
    r = Recipes::Create.call(user: buyer, name: "Mine", meal_type: "lunch", batch_servings: 1).recipe
    expect(Recipes::Publish.call(user: buyer, recipe: r, visibility: "plan_only").error).to eq(:not_allowed)
  end
end
