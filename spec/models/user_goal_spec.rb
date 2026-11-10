require "rails_helper"

RSpec.describe UserGoal do
  let(:user) { create_user }
  subject(:goal) { user.user_goal }

  it "is created with defaults together with the user" do
    expect(goal).to have_attributes(calorie_goal: 2000, protein_goal_g: 130, steps_goal: 7000,
                                    fat_goal_g: nil, carbs_goal_g: nil, weight_goal_kg: nil)
  end

  it "uses user_id as the primary key" do
    expect(goal.id).to eq(user.id)
  end

  it "is removed with the user" do
    user
    expect { user.destroy }.to change(described_class, :count).by(-1)
  end

  it "accepts custom values" do
    goal.update!(calorie_goal: 1800, fat_goal_g: 60, carbs_goal_g: 180, weight_goal_kg: 79.5)
    expect(goal.reload.weight_goal_kg).to eq(79.5)
  end

  it "rejects non-positive calories" do
    goal.calorie_goal = 0
    expect(goal).not_to be_valid
  end

  it "rejects negative macros and steps" do
    goal.assign_attributes(protein_goal_g: -1)
    expect(goal).not_to be_valid
    goal.assign_attributes(protein_goal_g: 130, steps_goal: -5)
    expect(goal).not_to be_valid
  end

  it "rejects a non-positive target weight" do
    goal.weight_goal_kg = 0
    expect(goal).not_to be_valid
  end

  it "enforces positive values at the database level" do
    goal.calorie_goal = -10
    expect { goal.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
  end
end
