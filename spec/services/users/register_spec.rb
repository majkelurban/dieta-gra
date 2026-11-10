require "rails_helper"

RSpec.describe Users::Register do
  let(:params) { { email_address: "a@example.com", display_name: "Test", password: "secret123" } }

  context "with valid params" do
    subject(:result) { described_class.call(**params) }

    it "succeeds and persists the user" do
      expect(result).to be_success
      expect(result.user).to be_persisted
    end

    it "creates default goals" do
      expect(result.user.user_goal).to have_attributes(calorie_goal: 2000, protein_goal_g: 130, steps_goal: 7000)
    end

    it "enables every default module" do
      expect(result.user.user_modules.pluck(:name, :enabled))
        .to match_array(UserModule::NAMES.map { |name| [ name, true ] })
    end

    it "passes extra attributes to the user" do
      user = described_class.call(**params, role: "creator", time_zone: "Europe/London").user
      expect(user).to have_attributes(role: "creator", time_zone: "Europe/London")
    end
  end

  context "with invalid params" do
    it "fails and saves nothing when the display name is missing" do
      result = nil
      expect { result = described_class.call(**params, display_name: " ") }
        .not_to change { [ User.count, UserGoal.count, UserModule.count ] }
      expect(result).not_to be_success
      expect(result.user.errors[:display_name]).to be_present
    end

    it "fails when the email is already taken" do
      described_class.call(**params)
      result = described_class.call(**params)
      expect(result).not_to be_success
      expect(User.count).to eq(1)
    end
  end

  context "when a later step fails" do
    it "rolls back the user" do
      allow_any_instance_of(UserGoal).to receive(:valid?).and_return(false)
      result = nil
      expect { result = described_class.call(**params) }.not_to change { [ User.count, UserGoal.count ] }
      expect(result).not_to be_success
    end
  end
end
