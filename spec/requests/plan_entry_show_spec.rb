require "rails_helper"

RSpec.describe "Meal view of a plan entry", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100, name: "Rice") }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:entry) { create_plan_entry(user:, recipe:, target_kcal: 300) }

  before { sign_in(user) }

  it "is linked from the plan card" do
    get root_path
    expect(Nokogiri::HTML(response.body).css("a[href='#{plan_entry_path(entry)}']")).not_to be_empty
  end

  it "shows the ingredients as they are now, the steps and the actions" do
    RecipeStep.create!(recipe:, position: 0, body: "Boil it")
    RecipeTag.create!(recipe:, tag: "quick")
    get plan_entry_path(entry)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Bowl", "Rice", "Boil it", "quick", I18n.t("meal.adjusted", kcal: 300))
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("form[action='#{eat_plan_entry_path(entry)}']")).not_to be_empty
    expect(doc.css("form[action='#{remove_plan_entry_path(entry)}']")).not_to be_empty
  end

  it "offers undo instead of eat/remove for an eaten entry" do
    MealPlans::MarkEaten.call(user:, entry:)
    get plan_entry_path(entry)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("form[action='#{uneat_plan_entry_path(entry)}']")).not_to be_empty
    expect(doc.css("form[action='#{eat_plan_entry_path(entry)}']")).to be_empty
    expect(doc.css("form[action='#{remove_plan_entry_path(entry)}']")).to be_empty
  end

  it "does not offer eating a future meal" do
    future = create_plan_entry(user:, recipe:, planned_on: user_today(user) + 2)
    get plan_entry_path(future)
    expect(Nokogiri::HTML(response.body).css("form[action='#{eat_plan_entry_path(future)}']")).to be_empty
  end

  it "answers 404 for somebody else's entry" do
    other = create_user(email_address: "o@example.com")
    foreign = create_plan_entry(user: other, recipe:)
    get plan_entry_path(foreign)
    expect(response).to have_http_status(:not_found)
  end

  it "says so when the recipe cannot be calculated" do
    empty = create_plan_entry(user:, recipe: create_recipe(author: user, name: "E", meal_type: "snack"), meal_type: "snack")
    get plan_entry_path(empty)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t("plan.cannot_calculate"))
  end
end
