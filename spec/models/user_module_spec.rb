require "rails_helper"

RSpec.describe UserModule do
  let!(:user) { create_user }

  it "uses UUIDv7 ids" do
    expect(user.user_modules.first.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end

  it "rejects unknown names" do
    expect(user.user_modules.build(name: "bogus")).not_to be_valid
  end

  it "rejects a duplicate module for the same user" do
    expect(user.user_modules.build(name: "training")).not_to be_valid
  end

  it "rejects a duplicate at the database level" do
    dup = user.user_modules.build(name: "training")
    expect { dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "requires a user" do
    expect(described_class.new(name: "training")).not_to be_valid
  end

  it "is destroyed with the user" do
    expect { user.destroy }.to change(described_class, :count).by(-UserModule::NAMES.size)
  end

  it "is removed by the database cascade when the user is deleted" do
    expect { User.where(id: user.id).delete_all }.to change(described_class, :count).by(-UserModule::NAMES.size)
  end

  describe "User#module_enabled?" do
    it "is true for enabled modules and false for disabled or unknown ones" do
      user.user_modules.find_by!(name: "training").update!(enabled: false)
      expect(user.module_enabled?(:supplements)).to be(true)
      expect(user.module_enabled?(:training)).to be(false)
      expect(user.module_enabled?(:bogus)).to be(false)
      expect(user.module_enabled?("supplements")).to be(true)
    end
  end
end
