require "rails_helper"

RSpec.describe "Review fixes 3" do
  let!(:a) { create_user(email_address: "a@example.com", role: "creator") }
  let!(:u1) { create_user(email_address: "u1@example.com") }
  let!(:u2) { create_user(email_address: "u2@example.com") }

  it "promotion candidates need 2 different owners and are found in SQL" do
    create_product(name: "Jam", owner: u1)
    expect(Products::PromotionCandidates.call).to be_empty
    create_product(name: "jam", owner: u2)
    expect(Products::PromotionCandidates.call.map(&:users_count)).to eq([ 2 ])
  end

  it "the database refuses an unknown meal type" do
    r = Recipes::Create.call(user: a, name: "X", meal_type: "lunch", batch_servings: 1).recipe
    expect { r.update_columns(meal_types: %w[brunch]) }.to raise_error(ActiveRecord::StatementInvalid)
  end
end

RSpec.describe "Opting out of plan stats", type: :request do
  it "drops the stored history of the plan" do
    a = create_user(email_address: "a@example.com", role: "creator")
    u1 = create_user(email_address: "u1@example.com")
    plan = CreatorPlans::Save.call(user: a, name: "P", days_count: 1).plan
    plan.update_columns(visibility: "public")
    CreatorPlanFollowing.create!(user: u1, creator_plan: plan, started_on: Date.current, share_stats: true)
    CreatorPlanStat.create!(creator_plan: plan, day: Date.current - 1, enough_data: false)
    sign_in(u1)
    patch sharing_creator_plan_path(plan), params: { share_stats: "0" }
    expect(CreatorPlanStat.where(creator_plan: plan, day: Date.current - 1)).to be_empty
    expect(CreatorPlanFollowing.find_by(user: u1, creator_plan: plan).share_stats).to be(false)
  end
end
