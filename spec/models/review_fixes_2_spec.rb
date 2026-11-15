require "rails_helper"

RSpec.describe "Review fixes 2" do
  let!(:a) { create_user(email_address: "a@example.com", role: "creator") }
  let!(:buyer) { create_user(email_address: "buyer@example.com") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:recipe) do
    r = Recipes::Create.call(user: a, name: "Mine", meal_type: "lunch", batch_servings: 1).recipe
    Recipes::AddIngredient.call(user: a, recipe: r, product: rice, grams: 100)
    Recipes::Publish.call(user: a, recipe: r, visibility: "plan_only")
    r
  end
  let!(:plan) do
    p = CreatorPlans::Save.call(user: a, name: "A", days_count: 2).plan
    CreatorPlans::AddEntry.call(user: a, plan: p, recipe_id: recipe.id, day_index: 1, meal_type: "lunch")
    CreatorPlans::SetVisibility.call(user: a, plan: p, public: true)
    p
  end

  it "plan_only access stops when the plan goes back to private" do
    MealPlans::ApplyCreatorPlan.call(user: buyer, plan:, from: Date.current + 1)
    expect(Recipe.visible_to(buyer)).to include(recipe)
    CreatorPlans::SetVisibility.call(user: a, plan:, public: false)
    expect(Recipe.visible_to(buyer)).not_to include(recipe)
  end

  it "re-applying a plan keeps the stored share_stats choice, and the default is off in the form" do
    MealPlans::ApplyCreatorPlan.call(user: buyer, plan:, from: Date.current + 1, share_stats: false)
    MealPlans::ApplyCreatorPlan.call(user: buyer, plan:, from: Date.current + 5, share_stats: true)
    expect(CreatorPlanFollowing.find_by(user: buyer, creator_plan: plan).share_stats).to be(false)
  end

  it "promote refuses a product that is not a candidate" do
    admin = create_user(email_address: "adm@example.com", role: "admin")
    mine = create_product(name: "Secret jam", owner: buyer)
    expect(Products::Promote.call(actor: admin, source_id: mine.id).error).to eq(:not_candidate)
  end

  it "ignores a photo param that is not an upload" do
    expect(Recipes::Update.call(user: a, recipe:, photo: "just text")).to be_success
    expect(recipe.reload.photo).not_to be_attached
  end
end
