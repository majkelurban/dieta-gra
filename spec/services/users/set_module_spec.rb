require "rails_helper"

RSpec.describe Users::SetModule do
  let!(:user) { create_user }

  it "disables a module" do
    described_class.call(user:, name: "training", enabled: false)
    expect(user.module_enabled?(:training)).to be(false)
  end

  it "enables it again without creating a duplicate" do
    described_class.call(user:, name: "training", enabled: false)
    expect { described_class.call(user:, name: "training", enabled: true) }
      .not_to change(UserModule, :count)
    expect(user.module_enabled?("training")).to be(true)
  end

  it "creates the row when it is missing" do
    user.user_modules.destroy_all
    expect { described_class.call(user:, name: "gamification", enabled: true) }
      .to change(UserModule, :count).by(1)
  end

  it "returns errors for an unknown module and saves nothing" do
    result = nil
    expect { result = described_class.call(user:, name: "bogus", enabled: true) }
      .not_to change(UserModule, :count)
    expect(result.errors[:name]).to be_present
  end
end
