require "rails_helper"

RSpec.describe Studio::PlanStats::Build do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:recipe) { Recipes::Create.call(user: creator, name: "Bowl", meal_type: "lunch", batch_servings: 1).recipe }
  let(:today) { Date.current }
  let!(:plan) do
    Recipes::AddIngredient.call(user: creator, recipe:, product: rice, grams: 100)
    Recipes::Publish.call(user: creator, recipe:)
    pl = CreatorPlans::Save.call(user: creator, name: "Cut", days_count: 7).plan
    CreatorPlans::AddEntry.call(user: creator, plan: pl, recipe_id: recipe.id, day_index: 1, meal_type: "lunch")
    CreatorPlans::AddEntry.call(user: creator, plan: pl, recipe_id: recipe.id, day_index: 2, meal_type: "lunch")
    CreatorPlans::SetVisibility.call(user: creator, plan: pl, public: true)
    pl
  end

  def follower(n, share: true)
    u = create_user(email_address: "f#{n}@example.com")
    res = MealPlans::ApplyCreatorPlan.call(user: u, plan:, from: today - 1, share_stats: share)
    expect(res).to be_success
    u
  end

  def eat_all(user)
    user.meal_plan_entries.where(source: "creator_plan").each { MealPlans::MarkEaten.call(user:, entry: _1) }
  end

  it "stores no numbers for 4 active people" do
    4.times { |i| eat_all(follower(i)) }
    stat = described_class.call(plan:, day: today)
    expect(stat.enough_data).to be(false)
    expect(stat.active_users).to be_nil
    expect(stat.streak_buckets).to be_nil
  end

  it "stores aggregates for 5 active people and no per-person data" do
    users = 5.times.map { |i| follower(i) }
    users.each { eat_all(_1) }
    stat = described_class.call(plan:, day: today)
    expect(stat.enough_data).to be(true)
    expect(stat.active_users).to eq(5)
    expect(stat.new_users).to eq(5)
    expect(stat.meals_eaten_pct).to be > 0
    expect(stat.streak_buckets.values.compact.sum).to be <= 5
    expect(stat.streak_buckets.values.compact).to all(be >= 5)
    expect(stat.weight_change_buckets).to be_nil
    expect(stat.attributes.values.join).not_to include("f0@example.com")
  end

  it "leaves out people who do not share and removes them at once when they opt out" do
    users = 5.times.map { |i| follower(i) }
    users.each { eat_all(_1) }
    expect(described_class.call(plan:, day: today).active_users).to eq(5)
    CreatorPlanFollowing.find_by(user: users.first).update!(share_stats: false)
    stat = described_class.call(plan:, day: today)
    expect(stat.enough_data).to be(false)
  end

  it "gives weight ranges only with 10+ people having two weigh-ins, and never single values" do
    users = 10.times.map { |i| follower(i) }
    users.each_with_index do |u, i|
      eat_all(u)
      BodyMeasurement.create!(user: u, measured_on: today - 1, weight_kg: 90)
      BodyMeasurement.create!(user: u, measured_on: today, weight_kg: 90 - (i < 5 ? 1 : 3))
    end
    w = described_class.call(plan:, day: today).weight_change_buckets
    expect(w.keys).not_to include("median", "q1", "q3", "values")
    expect(w["loss_0_2"]).to eq(5)
    expect(w["loss_2_5"]).to eq(5)
    BodyMeasurement.where(user: users.first).delete_all
    expect(described_class.call(plan:, day: today).weight_change_buckets).to be_nil
  end

  it "does not count the plan author or creators as followers" do
    5.times { |i| eat_all(follower(i)) }
    expect(described_class.call(plan:, day: today).enough_data).to be(true)
    MealPlans::ApplyCreatorPlan.call(user: creator, plan:, from: today - 1)
    eat_all(creator)
    expect(described_class.call(plan:, day: today).active_users).to eq(5)
  end

  it "rebuilds the same day without duplicates and serves a series" do
    5.times { |i| eat_all(follower(i)) }
    2.times { described_class.call(plan:, day: today) }
    expect(CreatorPlanStat.where(creator_plan: plan).count).to eq(1)
    expect(Studio::PlanStats::Series.call(plan:, from: today - 5, to: today).size).to eq(1)
  end
end

RSpec.describe "Studio plan stats page", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:other) { create_user(email_address: "o@example.com", role: "creator") }
  let!(:plan) { CreatorPlans::Save.call(user: creator, name: "Cut", days_count: 3).plan }

  it "shows the anonymity note, a 'not enough data' state, exports CSV, and is scoped to the author" do
    sign_in(creator)
    get stats_studio_plan_path(plan)
    expect(response.body).to include("min. 5")
    post rebuild_stats_studio_plan_path(plan)
    get stats_studio_plan_path(plan)
    expect(Nokogiri::HTML(response.body).at_css("[data-too-little]")).to be_present
    get stats_studio_plan_path(plan, format: :csv)
    expect(response.body).to start_with("day,active_users")
    delete session_path
    sign_in(other)
    get stats_studio_plan_path(plan)
    expect(response).to have_http_status(:not_found)
  end
end
