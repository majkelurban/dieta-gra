require "rails_helper"

RSpec.describe "Review gaps", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:other) { create_user(email_address: "o@example.com", role: "creator") }
  let!(:admin) { create_user(email_address: "d@example.com", role: "admin") }
  let!(:buyer) { create_user(email_address: "b@example.com") }
  let!(:rice) { create_product(name: "Rice") }
  let(:recipe) do
    r = Recipes::Create.call(user: creator, name: "Mine", meal_type: "lunch", batch_servings: 1).recipe
    Recipes::AddIngredient.call(user: creator, recipe: r, product: rice, grams: 100)
    r
  end

  it "another creator's private plan is a 404 for show, apply and sharing" do
    plan = CreatorPlans::Save.call(user: creator, name: "Secret", days_count: 1).plan
    sign_in(buyer)
    get creator_plan_path(plan)
    expect(response).to have_http_status(:not_found)
    post apply_creator_plan_path(plan), params: { from: Date.current + 1 }
    expect(response).to have_http_status(:not_found)
    patch sharing_creator_plan_path(plan), params: { share_stats: "1" }
    expect(response).to have_http_status(:not_found)
  end

  it "a recipe used in a buyer's calendar cannot be hidden or deleted by its author (M13)" do
    Recipes::Publish.call(user: creator, recipe:, visibility: "public")
    MealPlans::AddEntry.call(user: buyer, recipe:, planned_on: Date.current + 1, meal_type: "lunch")
    expect(Recipes::Unpublish.call(user: creator, recipe:).error).to eq(:in_use)
    sign_in(creator)
    expect { delete studio_recipe_path(recipe) }.not_to change(Recipe, :count)
  end

  it "rejects a photo of the wrong type" do
    sign_in(creator)
    file = Rack::Test::UploadedFile.new(StringIO.new("hello"), "text/plain", original_filename: "a.txt")
    patch studio_recipe_path(recipe), params: { recipe: { name: "Mine", photo: file } }
    expect(recipe.reload.photo).not_to be_attached
  end

  it "lets an admin edit another author's plan, but not a creator" do
    plan = CreatorPlans::Save.call(user: creator, name: "P", days_count: 2).plan
    sign_in(other)
    get edit_studio_plan_path(plan)
    expect(response).to have_http_status(:not_found)
    sign_in(admin)
    get edit_studio_plan_path(plan)
    expect(response).to have_http_status(:ok)
  end
end
