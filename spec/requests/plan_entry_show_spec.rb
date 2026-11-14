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

  it "shows the logged numbers of an eaten meal even if the product changed afterwards" do
    MealPlans::MarkEaten.call(user:, entry:)
    product.update!(kcal_100g: 400)
    get plan_entry_path(entry)
    expect(response.body).to include(I18n.t("meal.logged"))
    expect(Nokogiri::HTML(response.body).at_css("section[aria-label='#{I18n.t("meal.totals")}']").text).to include("300")
  end

  it "says it cannot be calculated when the target is below what the recipe allows" do
    allow(Recipes::Scale).to receive(:call).and_return(Recipes::Scale::Result.new(lines: [], totals: nil, factor: nil, deviation_kcal: nil, error: :target_too_low))
    get plan_entry_path(entry)
    expect(response.body).to include(I18n.t("plan.cannot_calculate"))
  end

  it "still offers remove for a future meal" do
    future = create_plan_entry(user:, recipe:, planned_on: user_today(user) + 2)
    get plan_entry_path(future)
    expect(Nokogiri::HTML(response.body).css("form[action='#{remove_plan_entry_path(future)}']")).not_to be_empty
  end
end

RSpec.describe "Plan card as a link", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:entry) { create_plan_entry(user:, recipe:) }

  before { sign_in(user) }

  it "stretches the link over the whole card and keeps the eat button above it" do
    get root_path
    card = Nokogiri::HTML(response.body).at_css("li[data-entry-id='#{entry.id}']")
    expect(card["class"]).to include("relative")
    expect(card.at_css("a[href='#{plan_entry_path(entry)}']")["class"]).to include("after:absolute", "after:inset-0")
    expect(card.at_css("form[action='#{eat_plan_entry_path(entry)}'] button, form[action='#{eat_plan_entry_path(entry)}'] input[type=submit]")["class"]).to include("z-10")
  end
end

RSpec.describe "Product entries on the plan screens", type: :request do
  let(:user) { create_user }
  let(:eggs) { create_product(name: "Eggs", kcal_100g: 140) }
  let(:tomorrow) { user_today(user) + 1 }

  before { sign_in(user) }

  it "shows a planned product with its grams and a remove button, and no recipe link" do
    entry = MealPlans::AddProductEntry.call(user:, product: eggs, grams: 120, planned_on: tomorrow, meal_type: "breakfast").entry
    get root_path(date: tomorrow)
    doc = Nokogiri::HTML(response.body)
    card = doc.css("li[data-entry-id='#{entry.id}']")
    expect(card.text).to include("Eggs", "120")
    expect(card.css("a[href='#{plan_entry_path(entry)}']")).to be_empty
    expect(card.css("form[action^='#{remove_plan_entry_path(entry)}']")).not_to be_empty
  end

  it "has no meal screen for a product entry (404)" do
    entry = MealPlans::AddProductEntry.call(user:, product: eggs, grams: 120, planned_on: tomorrow, meal_type: "breakfast").entry
    get plan_entry_path(entry)
    expect(response).to have_http_status(:not_found)
  end

  it "marks a past product entry eaten and removes a planned one" do
    past = MealPlans::AddProductEntry.call(user:, product: eggs, grams: 120, planned_on: user_today(user) - 1, meal_type: "lunch").entry
    post eat_plan_entry_path(past)
    expect(response).to have_http_status(:see_other)
    expect(past.reload).to be_eaten
    future = MealPlans::AddProductEntry.call(user:, product: eggs, grams: 50, planned_on: tomorrow, meal_type: "lunch").entry
    delete remove_plan_entry_path(future)
    expect(MealPlanEntry.exists?(future.id)).to be(false)
  end

  it "lists an overdue product entry and does not offer it in fit-to-goal" do
    today = user_today(user)
    UserGoal.find_by(user_id: user.id).update!(calorie_goal: 2000)
    MealPlans::AddProductEntry.call(user:, product: eggs, grams: 120, planned_on: today, meal_type: "lunch")
    MealPlans::AddProductEntry.call(user:, product: eggs, grams: 60, planned_on: today - 1, meal_type: "lunch")
    get root_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Eggs")
    get new_fit_to_goal_path(date: today)
    expect(response.body).not_to include("entry_ids[]")
  end
end

RSpec.describe "Changing the kcal variant from the meal view", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100, name: "Rice") }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:entry) { create_plan_entry(user:, recipe:) }

  before { sign_in(user) }

  it "shows the variant tiles with the current one selected, none for an eaten meal" do
    entry.update!(target_kcal: 300)
    get plan_entry_path(entry)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("input[name=target_kcal]").size).to be > 1
    expect(doc.css("input[name=target_kcal][checked]").map { _1["value"] }).to eq([ "300" ])
    MealPlans::MarkEaten.call(user:, entry:)
    get plan_entry_path(entry)
    expect(Nokogiri::HTML(response.body).css("input[name=target_kcal]")).to be_empty
  end

  it "saves a variant, redirects 303 and shows the new amount" do
    patch variant_plan_entry_path(entry), params: { target_kcal: "300" }
    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(plan_entry_path(entry))
    expect(entry.reload.target_kcal).to eq(300)
    follow_redirect!
    expect(response.body).to include(I18n.t("meal.adjusted", kcal: 300))
  end

  it "goes back to the recipe as stored with a blank target" do
    entry.update!(target_kcal: 300)
    patch variant_plan_entry_path(entry), params: { target_kcal: "base" }
    expect(entry.reload.target_kcal).to be_nil
  end

  it "refuses a target that is not offered, junk, and an eaten entry" do
    [ "333", "abc", "1e3" ].each do |bad|
      patch variant_plan_entry_path(entry), params: { target_kcal: bad }
      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to be_present
    end
    expect(entry.reload.target_kcal).to be_nil
    MealPlans::MarkEaten.call(user:, entry:)
    patch variant_plan_entry_path(entry), params: { target_kcal: "300" }
    expect(flash[:alert]).to be_present
  end

  it "refuses a missing target param instead of resetting to base" do
    entry.update!(target_kcal: 300)
    patch variant_plan_entry_path(entry)
    expect(flash[:alert]).to be_present
    expect(entry.reload.target_kcal).to eq(300)
  end

  it "shows no checked tile for a custom target and the form still sends an explicit value" do
    entry.update!(target_kcal: 333)
    get plan_entry_path(entry)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("input[name=target_kcal][checked]")).to be_empty
    expect(doc.css("input[name=target_kcal][value=base]")).not_to be_empty
  end

  it "404s on somebody else's entry and on array params" do
    other = create_plan_entry(user: create_user(email_address: "o@example.com"), recipe:)
    patch variant_plan_entry_path(other), params: { target_kcal: "300" }
    expect(response).to have_http_status(:not_found)
    patch variant_plan_entry_path(entry), params: { target_kcal: [ "300" ] }
    expect(entry.reload.target_kcal).to be_nil
  end
end

RSpec.describe "Rating an eaten meal", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:entry) { create_plan_entry(user:, recipe:) }

  before { sign_in(user) }

  it "shows the three buttons only for an eaten meal, the current one pressed" do
    get plan_entry_path(entry)
    expect(Nokogiri::HTML(response.body).css("[aria-pressed]")).to be_empty
    MealPlans::MarkEaten.call(user:, entry:)
    Recipes::Rate.call(user:, recipe:, score: 1)
    get plan_entry_path(entry)
    buttons = Nokogiri::HTML(response.body).css("button[aria-pressed]")
    expect(buttons.size).to eq(3)
    expect(buttons.select { _1["aria-pressed"] == "true" }.size).to eq(1)
  end

  it "saves the rating of an eaten meal and changes it on a second tap" do
    MealPlans::MarkEaten.call(user:, entry:)
    post rate_plan_entry_path(entry), params: { score: "1" }
    expect(response).to have_http_status(:see_other)
    expect(RecipeRating.find_by(user:, recipe:).score).to eq(1)
    post rate_plan_entry_path(entry), params: { score: "-1" }
    expect(RecipeRating.where(user:, recipe:).pluck(:score)).to eq([ -1 ])
  end

  it "refuses a meal not eaten yet, a bad score and a product entry" do
    post rate_plan_entry_path(entry), params: { score: "1" }
    expect(flash[:alert]).to be_present
    MealPlans::MarkEaten.call(user:, entry:)
    [ "2", "abc", "", "1\n", [ "1" ] ].each do |bad|
      post rate_plan_entry_path(entry), params: { score: bad }
      expect(flash[:alert]).to be_present
    end
    expect(RecipeRating.count).to eq(0)
    p_entry = MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: Date.current, meal_type: "snack").entry
    post rate_plan_entry_path(p_entry), params: { score: "1" }
    expect(RecipeRating.count).to eq(0)
  end

  it "404s on somebody else's entry" do
    other = create_plan_entry(user: create_user(email_address: "o@example.com"), recipe:)
    post rate_plan_entry_path(other), params: { score: "1" }
    expect(response).to have_http_status(:not_found)
  end
end
