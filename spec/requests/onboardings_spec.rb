require "rails_helper"

RSpec.describe "Onboarding", type: :request do
  let(:user) { create_user(onboarded: false) }
  let(:valid) { { weight_kg: "100,5", height_cm: "168", birth_year: "1997", sex: "male", goal_mode: "lose", weight_goal_kg: "80", training_days: %w[1 3 5] } }

  before { sign_in(user) }

  it "redirects a new account to the survey from any page" do
    get root_path
    expect(response).to redirect_to(onboarding_path)
  end

  it "shows the survey" do
    get onboarding_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("weight_kg")
  end

  it "saves the weight, computes goals and unlocks the app without circumferences" do
    patch onboarding_path, params: valid
    expect(response).to redirect_to(root_path)
    user.reload
    expect(user).to be_onboarded
    goal = user.user_goal
    expect(goal.height_cm).to eq(168)
    expect(goal.weight_goal_kg).to eq(80)
    expect(goal.training_days).to eq([ 1, 3, 5 ])
    expect(goal.protein_goal_g).to eq(181)
    expect(goal.calorie_goal).to be_between(1200, 3500)
    expect(user.body_measurements.order(:measured_on).last.weight_kg).to eq(BigDecimal("100.5"))
    get onboarding_path
    expect(response).to redirect_to(root_path)
  end

  it "saves optional circumferences when given" do
    patch onboarding_path, params: valid.merge(waist_cm: "95")
    expect(user.body_measurements.order(:measured_on).last.waist_cm).to eq(95)
  end

  it "keeps an explicit calorie goal" do
    patch onboarding_path, params: valid.merge(calorie_goal: "2300")
    expect(user.reload.user_goal.calorie_goal).to eq(2300)
  end

  it "rejects a missing weight and stays on the survey" do
    patch onboarding_path, params: valid.except(:weight_kg)
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.reload).not_to be_onboarded
  end

  it "requires a goal weight when losing" do
    patch onboarding_path, params: valid.except(:weight_goal_kg)
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.reload).not_to be_onboarded
  end

  it "does not require a goal weight when maintaining" do
    patch onboarding_path, params: valid.except(:weight_goal_kg).merge(goal_mode: "maintain")
    expect(response).to redirect_to(root_path)
  end

  it "rejects a weight that is not a number" do
    patch onboarding_path, params: valid.merge(weight_kg: "abc")
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.reload).not_to be_onboarded
  end
end

RSpec.describe "Onboarding for an existing account", type: :request do
  it "does not trap an onboarded user" do
    sign_in(create_user)
    get root_path
    expect(response).not_to redirect_to(onboarding_path)
  end

  it "requires sign in for the survey" do
    get onboarding_path
    expect(response).to redirect_to(new_session_path)
  end
end

RSpec.describe "Onboarding input validation", type: :request do
  let(:user) { create_user(onboarded: false) }
  let(:valid) { { weight_kg: "100", height_cm: "168", birth_year: "1997", sex: "male", goal_mode: "lose", weight_goal_kg: "80" } }

  before { sign_in(user) }

  %w[height_cm birth_year weight_goal_kg steps_goal calorie_goal].each do |field|
    it "rejects garbage in #{field}" do
      patch onboarding_path, params: valid.merge(field => "abc")
      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload).not_to be_onboarded
    end
  end

  it "blames the circumference, not the weight, and saves nothing" do
    patch onboarding_path, params: valid.merge(waist_cm: "5")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Talia")
    expect(user.reload).not_to be_onboarded
    expect(user.body_measurements).to be_empty
  end
end
