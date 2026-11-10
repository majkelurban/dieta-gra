require "rails_helper"

RSpec.describe UserGoal do
  let!(:user) { create_user }
  subject(:goal) { user.user_goal }

  it "is created with defaults together with the user" do
    expect(goal).to have_attributes(calorie_goal: 2000, protein_goal_g: 130, steps_goal: 7000,
                                    fat_goal_g: nil, carbs_goal_g: nil, weight_goal_kg: nil)
  end

  it "uses user_id as the primary key" do
    expect(goal.id).to eq(user.id)
  end

  it "accepts custom values" do
    goal.update!(calorie_goal: 1800, fat_goal_g: 60, carbs_goal_g: 180, weight_goal_kg: 79.5)
    expect(goal.reload.weight_goal_kg).to eq(BigDecimal("79.5"))
  end

  describe "removal" do
    it "is destroyed with the user" do
      expect { user.destroy }.to change(described_class, :count).by(-1)
    end

    it "is removed by the database cascade when the user is deleted without callbacks" do
      expect { User.where(id: user.id).delete_all }.to change(described_class, :count).by(-1)
    end
  end

  describe "validations" do
    it "requires the NOT NULL fields" do
      %i[calorie_goal protein_goal_g steps_goal].each do |attr|
        goal.public_send(:"#{attr}=", nil)
        expect(goal).not_to be_valid, "expected nil #{attr} to be invalid"
        goal.reload
      end
    end

    it "allows nil for the optional fields" do
      goal.assign_attributes(fat_goal_g: nil, carbs_goal_g: nil, weight_goal_kg: nil)
      expect(goal).to be_valid
    end

    it "rejects non-integers" do
      goal.calorie_goal = 1.5
      expect(goal).not_to be_valid
    end

    it "accepts zero for protein, steps, fat and carbs" do
      goal.assign_attributes(protein_goal_g: 0, steps_goal: 0, fat_goal_g: 0, carbs_goal_g: 0)
      expect(goal).to be_valid
    end

    {
      calorie_goal: [ 0, 20_001 ],
      protein_goal_g: [ -1, 1001 ],
      fat_goal_g: [ -1, 1001 ],
      carbs_goal_g: [ -1, 2001 ],
      steps_goal: [ -1, 200_001 ],
      weight_goal_kg: [ 0, 1000 ]
    }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} = #{value}" do
          goal.public_send(:"#{attr}=", value)
          expect(goal).not_to be_valid
          expect(goal.errors[attr]).to be_present
        end
      end
    end
  end

  describe "database constraints" do
    {
      calorie_goal: 0,
      protein_goal_g: -1,
      fat_goal_g: -1,
      carbs_goal_g: 2001,
      steps_goal: 200_001,
      weight_goal_kg: 0
    }.each do |attr, value|
      it "rejects #{attr} = #{value}" do
        goal.public_send(:"#{attr}=", value)
        expect { goal.save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation, /user_goals_#{attr}_check/)
      end
    end
  end
end
