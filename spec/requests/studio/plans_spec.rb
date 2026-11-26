require "rails_helper"

RSpec.describe "Studio creator plans", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:other) { create_user(email_address: "o@example.com", role: "creator") }
  let!(:plain) { create_user(email_address: "p@example.com") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:pub) { Recipes::Create.call(user: creator, name: "Pub", meal_type: "lunch", batch_servings: 1).recipe }
  let!(:priv) { Recipes::Create.call(user: creator, name: "Priv", meal_type: "dinner", batch_servings: 1).recipe }

  before do
    [ pub, priv ].each { Recipes::AddIngredient.call(user: creator, recipe: _1, product: rice, grams: 100) }
    Recipes::Publish.call(user: creator, recipe: pub)
  end

  def plan(days: 3, name: "Cut") = CreatorPlans::Save.call(user: creator, name:, days_count: days).plan

  it "403s a normal user from the Studio" do
    sign_in(plain)
    get studio_plans_path
    expect(response).to have_http_status(:forbidden)
  end

  it "creates a plan, adds entries, publishes only with public recipes, shortening drops entries" do
    sign_in(creator)
    post studio_plans_path, params: { creator_plan: { name: "Cut", days_count: "3", kcal_base: "2000" } }
    p = creator.creator_plans.find_by!(name: "Cut")
    post add_entry_studio_plan_path(p), params: { day_index: 1, meal_type: "lunch", recipe_id: priv.id }
    post publish_studio_plan_path(p)
    expect(p.reload.visibility).to eq("private")
    post add_entry_studio_plan_path(p), params: { day_index: 3, meal_type: "lunch", recipe_id: pub.id }
    get edit_studio_plan_path(p)
    expect(Nokogiri::HTML(response.body).at_css("[data-day='3']").text).to include("Pub")
    p.entries.find_by(recipe: priv).destroy
    post publish_studio_plan_path(p)
    expect(p.reload.visibility).to eq("public")
    post add_entry_studio_plan_path(p), params: { day_index: 1, meal_type: "dinner", recipe_id: priv.id }
    expect(p.entries.count).to eq(1)
    patch studio_plan_path(p), params: { creator_plan: { name: "Cut", days_count: "2" } }
    expect(p.entries.count).to eq(0)
  end

  it "rejects garbage and other people's plans" do
    theirs = CreatorPlans::Save.call(user: other, name: "Theirs", days_count: 2).plan
    sign_in(creator)
    get edit_studio_plan_path(theirs)
    expect(response).to have_http_status(:not_found)
    post studio_plans_path, params: { creator_plan: { name: "", days_count: "99" } }
    expect(response).to have_http_status(:unprocessable_content)
    p = plan
    post add_entry_studio_plan_path(p), params: { day_index: 9, meal_type: "lunch", recipe_id: pub.id }
    post add_entry_studio_plan_path(p), params: { day_index: "x", meal_type: "lunch", recipe_id: "nope" }
    expect(p.entries.count).to eq(0)
  end

  it "applies a public plan over the calendar as creator_plan entries, next to meals already in the slot" do
    p = plan(days: 2)
    CreatorPlans::AddEntry.call(user: creator, plan: p, recipe_id: pub.id, day_index: 1, meal_type: "lunch")
    CreatorPlans::AddEntry.call(user: creator, plan: p, recipe_id: pub.id, day_index: 2, meal_type: "lunch")
    CreatorPlans::SetVisibility.call(user: creator, plan: p, public: true)
    start = FoodLog::Entries.today_for(plain) + 1
    MealPlans::AddEntry.call(user: plain, recipe: pub, planned_on: start, meal_type: "lunch")
    sign_in(plain)
    get creator_plans_path
    expect(response.body).to include("Cut")
    post apply_creator_plan_path(p), params: { from: start.iso8601 }
    expect(response).to have_http_status(:see_other)
    entries = plain.meal_plan_entries.where(source: "creator_plan")
    expect(entries.map(&:planned_on)).to match_array([ start, start + 1 ])
    expect(plain.meal_plan_entries.where(planned_on: start, meal_type: "lunch").count).to eq(2)
    post apply_creator_plan_path(p), params: { from: (start + 400).iso8601 }
    expect(response).to redirect_to(creator_plan_path(p))
  end

  it "hides private plans from others" do
    p = plan
    sign_in(plain)
    get creator_plan_path(p)
    expect(response).to have_http_status(:not_found)
    expect(MealPlans::ApplyCreatorPlan.call(user: plain, plan: p, from: Date.current).error).to eq(:plan_not_visible)
  end
end
