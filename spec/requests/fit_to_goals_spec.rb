require "rails_helper"

RSpec.describe "Fit to goal", type: :request do
  let(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let!(:dinner_recipe) { create_recipe(author: user, name: "Big dinner", meal_type: "dinner").tap { add_ingredient(recipe: _1, product:, grams: 600) } }
  let!(:breakfast_recipe) { create_recipe(author: user, name: "Small breakfast", meal_type: "breakfast").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:dinner) { create_plan_entry(user:, recipe: dinner_recipe, meal_type: "dinner") }
  let!(:breakfast) { create_plan_entry(user:, recipe: breakfast_recipe, meal_type: "breakfast") }
  let(:ids) { [ dinner.id, breakfast.id ] }

  before do
    UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 1600)
    sign_in(user)
  end

  it "offers the button on the plan only when there is something to recalculate" do
    get root_path
    expect(response.body).to include(new_fit_to_goal_path(date: today.iso8601))
    MealPlanEntry.delete_all
    get root_path
    expect(response.body).not_to include(new_fit_to_goal_path(date: today.iso8601))
  end

  it "does not offer it on past days" do
    get root_path(date: today - 1)
    expect(response.body).not_to include("fit_to_goal/new")
  end

  describe "choosing" do
    it "lists uneaten meals as checked checkboxes" do
      eaten = create_plan_entry(user:, recipe: breakfast_recipe, meal_type: "snack")
      MealPlans::MarkEaten.call(user:, entry: eaten)
      get new_fit_to_goal_path(date: today.iso8601)
      boxes = Nokogiri::HTML(response.body).css("input[type=checkbox][name='entry_ids[]']")
      expect(boxes.map { _1["value"] }).to contain_exactly(dinner.id, breakfast.id)
      expect(boxes.all? { _1["checked"] }).to be(true)
    end

    it "returns 404 for a bad date" do
      get new_fit_to_goal_path(date: "nope")
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "preview" do
    it "shows the new energy and saves nothing" do
      expect { post fit_to_goal_path, params: { date: today.iso8601, entry_ids: ids } }.not_to change { MealPlanEntry.pluck(:target_kcal) }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Big dinner", "1200", "400")
      form = Nokogiri::HTML(response.body).css("form[action='#{fit_to_goal_path}']").last
      expect(form.css("input[name=apply]").first["value"]).to eq("1")
      expect(form.css("input[name='entry_ids[]']").map { _1["value"] }).to contain_exactly(*ids)
    end

    it "shows an error and keeps the choice when nothing is ticked" do
      post fit_to_goal_path, params: { date: today.iso8601 }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("fit.errors.no_entries"))
    end

    it "explains a missing goal" do
      UserGoal.where(user_id: user.id).delete_all
      post fit_to_goal_path, params: { date: today.iso8601, entry_ids: ids }
      expect(response.body).to include(I18n.t("fit.errors.no_goal"))
    end
  end

  describe "saving" do
    it "saves the targets and goes back to the plan day" do
      post fit_to_goal_path, params: { date: today.iso8601, entry_ids: ids, apply: "1" }
      expect(response).to redirect_to(root_path(date: today))
      expect(response).to have_http_status(:see_other)
      expect(dinner.reload.target_kcal).to eq(1200)
      expect(breakfast.reload.target_kcal).to eq(400)
      follow_redirect!
      expect(response.body).to include(I18n.t("flash.fit.saved", count: 2, kcal: 1600))
    end

    it "does not touch somebody else's entries" do
      other = create_user(email_address: "o@example.com")
      foreign = create_plan_entry(user: other, recipe: breakfast_recipe)
      post fit_to_goal_path, params: { date: today.iso8601, entry_ids: [ foreign.id ], apply: "1" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(foreign.reload.target_kcal).to be_nil
    end
  end

  it "requires a signed-in user" do
    delete session_path
    get new_fit_to_goal_path(date: today.iso8601)
    expect(response).to redirect_to(new_session_path)
  end
end

RSpec.describe "Fit to goal params", type: :request do
  let(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let!(:entry) { create_plan_entry(user:, recipe: create_recipe(author: user, name: "R", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) }) }

  before do
    UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 1000)
    sign_in(user)
  end

  it "treats a non-array or hash entry_ids as nothing ticked, without a 500" do
    [ { entry_ids: "foo" }, { entry_ids: { a: "b" } } ].each do |extra|
      post fit_to_goal_path, params: { date: today.iso8601 }.merge(extra)
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "survives a huge or non-uuid list" do
    post fit_to_goal_path, params: { date: today.iso8601, entry_ids: Array.new(1000) { "x" } }
    expect(response).to have_http_status(:unprocessable_content)
    post fit_to_goal_path, params: { date: today.iso8601, entry_ids: [ "not-a-uuid" ] }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "answers 404 for a hash date" do
    post fit_to_goal_path, params: { date: { a: "b" }, entry_ids: [ entry.id ] }
    expect(response).to have_http_status(:not_found)
  end

  it "rejects a stale digest on save" do
    post fit_to_goal_path, params: { date: today.iso8601, entry_ids: [ entry.id ], apply: "1", digest: "stale" }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include(I18n.t("fit.errors.changed"))
    expect(entry.reload.target_kcal).to be_nil
  end

  it "does not leak a foreign entry on preview" do
    other = create_user(email_address: "o@example.com")
    foreign = create_plan_entry(user: other, recipe: entry.recipe)
    post fit_to_goal_path, params: { date: today.iso8601, entry_ids: [ foreign.id ] }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "shows the no-goal notice on the choice screen" do
    UserGoal.where(user_id: user.id).delete_all
    get new_fit_to_goal_path(date: today.iso8601)
    expect(response.body).to include(I18n.t("fit.errors.no_goal"))
    expect(response.body).not_to include("entry_ids[]")
  end
end
