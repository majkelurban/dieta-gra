require "rails_helper"

RSpec.describe Energy::Target do
  let(:user) { create_user }

  def setup_goal(mode:, weight: 90, goal_kg: 80, calories: 2000, height: 180, birth_year: 1990, sex: "male")
    user.user_goal.update!(goal_mode: mode, weight_goal_kg: goal_kg, calorie_goal: calories, height_cm: height, birth_year:, sex:)
    user.body_measurements.create!(measured_on: Date.current, weight_kg: weight) if weight
  end

  it "returns no target without a mode" do
    res = described_class.call(user:)
    expect(res).to be_success
    expect(res.target?).to be(false)
    expect(res.mode).to be_nil
  end

  it "fails without a user" do
    expect(described_class.call(user: nil).error).to eq(:user_required)
  end

  it "computes the slow lose target: a 550 kcal deficit lifts the burn above the calorie goal" do
    setup_goal(mode: "lose")
    res = described_class.call(user:)
    expect(res.daily_delta).to eq(-550)
    expect(res.pace_kg_week).to eq(0.5)
    expect(res.target_total).to eq(2550)
    expect(res.activity_kcal).to eq(res.target_total - Energy::DailyBurn.call(user:).bmr.round)
    expect(res.steps_needed).to be_positive
    expect(res.weeks_to_goal).to eq(20)
    expect(res.aggressive).to be(false)
  end

  it "fast lose doubles the pace, flags it, and caps at 1% of body weight a week" do
    setup_goal(mode: "lose_fast", weight: 90)
    res = described_class.call(user:)
    expect(res.pace_kg_week).to eq(0.9)
    expect(res.daily_delta).to eq(-990)
    expect(res.aggressive).to be(true)
    expect(res.weeks_to_goal).to eq(12)
  end

  it "fast pace is capped below 1 kg for lighter users, and the weeks use the capped pace" do
    setup_goal(mode: "lose_fast", weight: 70, goal_kg: 63)
    res = described_class.call(user:)
    expect(res.pace_kg_week).to eq(0.7)
    expect(res.weeks_to_goal).to eq(10)
  end

  it "subtracts the day's logged workouts before converting the rest to steps" do
    setup_goal(mode: "lose")
    base = described_class.call(user:)
    user.activity_logs.create!(performed_on: Date.current, sport: Energy::Sports::MET.keys.first, minutes: 60)
    res = described_class.call(user:)
    expect(res.workouts_kcal).to be_positive
    expect(res.target_total).to eq(base.target_total)
    expect(res.steps_needed).to be < base.steps_needed
  end

  it "reports the burn above the target as room to eat more" do
    setup_goal(mode: "lose")
    expect(described_class.call(user:).extra_kcal).to eq(0)
    user.step_logs.create!(logged_on: Date.current, steps: 40_000)
    expect(described_class.call(user:).extra_kcal).to be_positive
  end

  it "maintain has no delta and no weeks" do
    setup_goal(mode: "maintain")
    res = described_class.call(user:)
    expect(res.daily_delta).to eq(0)
    expect(res.weeks_to_goal).to be_nil
    expect(res.aggressive).to be(false)
  end

  it "gain adds a surplus, so the burn target drops below the calorie goal" do
    setup_goal(mode: "gain", goal_kg: 95)
    res = described_class.call(user:)
    expect(res.daily_delta).to eq(275)
    expect(res.target_total).to be < 2000
    expect(res.weeks_to_goal).to eq(20)
  end

  it "never lets the target total drop below the BMR" do
    setup_goal(mode: "gain", calories: 1000)
    bmr = Energy::DailyBurn.call(user:).bmr
    res = described_class.call(user:)
    expect(res.target_total).to eq(bmr.round)
    expect(res.activity_kcal).to eq(0)
    expect(res.below_bmr).to be(true)
  end

  it "stops pushing once the goal weight is reached" do
    setup_goal(mode: "lose", weight: 79.5, goal_kg: 80)
    res = described_class.call(user:)
    expect(res.goal_reached).to be(true)
    expect(res.daily_delta).to eq(0)
    expect(res.aggressive).to be(false)
  end

  it "reports missing profile data and gives no target without a BMR" do
    setup_goal(mode: "lose", height: nil, birth_year: nil)
    res = described_class.call(user:)
    expect(res.target?).to be(false)
    expect(res.missing).to include(:height, :birth_year)
  end

  it "works without a goal weight (maintain/lose still return a target)" do
    setup_goal(mode: "lose", goal_kg: nil)
    res = described_class.call(user:)
    expect(res.target?).to be(true)
    expect(res.weeks_to_goal).to be_nil
  end
end
