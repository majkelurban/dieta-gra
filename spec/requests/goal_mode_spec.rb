require "rails_helper"

RSpec.describe "Goal mode" do
  let(:user) { create_user }

  before { sign_in(user) }

  it "saves a valid mode and rejects an unknown one" do
    patch goals_measurements_path, params: { goal: { goal_mode: "lose_fast", weight_goal_kg: "80" } }
    expect(user.user_goal.reload.goal_mode).to eq("lose_fast")
    patch goals_measurements_path, params: { goal: { goal_mode: "bogus" } }
    expect(user.user_goal.reload.goal_mode).to eq("lose_fast")
  end

  it "clears the mode with the empty choice" do
    user.user_goal.update!(goal_mode: "gain")
    patch goals_measurements_path, params: { goal: { goal_mode: "" } }
    expect(user.user_goal.reload.goal_mode).to be_nil
  end

  it "shows the target sentence and the fast warning on the plan screen" do
    user.user_goal.update!(goal_mode: "lose_fast", height_cm: 180, birth_year: 1990, sex: "male", weight_goal_kg: 80)
    user.body_measurements.create!(measured_on: Date.current, weight_kg: 90)
    get root_path
    expect(response.body).to include("data-energy-target").and include("data-energy-fast-warning")
    expect(response.body).to include("spalaj dziś").and include("0,9 kg")
  end

  it "shows neither without a mode, and the ring keeps the old goal" do
    get root_path
    expect(response.body).not_to include("data-energy-target")
    expect(response.body).not_to include("data-energy-fast-warning")
  end

  it "shows the extra-burn bar only when the day's burn passes the target" do
    user.user_goal.update!(goal_mode: "lose", height_cm: 180, birth_year: 1990, sex: "male")
    user.body_measurements.create!(measured_on: Date.current, weight_kg: 90)
    get root_path
    expect(response.body).not_to include("data-extra-burn")
    user.step_logs.create!(logged_on: Date.current, steps: 40_000)
    get root_path
    expect(response.body).to include("data-extra-burn").and include("ponad dzisiejszy cel")
  end

  it "saves the steps goal and rejects an absurd one" do
    patch goals_measurements_path, params: { goal: { steps_goal: "12000" } }
    expect(user.user_goal.reload.steps_goal).to eq(12_000)
    patch goals_measurements_path, params: { goal: { steps_goal: "999999" } }
    expect(user.user_goal.reload.steps_goal).to eq(12_000)
  end

  it "accepts spaces as thousands separators in the steps goal" do
    patch goals_measurements_path, params: { goal: { steps_goal: "12 000" } }
    expect(user.user_goal.reload.steps_goal).to eq(12_000)
    patch goals_measurements_path, params: { goal: { steps_goal: "12\u00A0500" } }
    expect(user.user_goal.reload.steps_goal).to eq(12_500)
  end

  it "names the bad field and saves nothing when one value is wrong" do
    patch goals_measurements_path, params: { goal: { weight_goal_kg: "80", steps_goal: "abc" } }
    expect(user.user_goal.reload.weight_goal_kg).to be_nil
    follow_redirect!
    expect(response.body).to include("Nic nie zapisano").and include("Cel: kroki dziennie")
  end

  it "does not call the usual steps extra burn" do
    user.user_goal.update!(goal_mode: "lose", height_cm: 180, birth_year: 1990, sex: "male", steps_goal: 40_000)
    user.body_measurements.create!(measured_on: Date.current, weight_kg: 90)
    user.step_logs.create!(logged_on: Date.current, steps: 40_000)
    get root_path
    expect(response.body).not_to include("data-extra-burn")
  end

  it "the DB refuses an unknown mode" do
    expect { user.user_goal.update_column(:goal_mode, "bogus") }.to raise_error(ActiveRecord::CheckViolation)
  end
end
