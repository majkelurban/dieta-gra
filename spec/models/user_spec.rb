require "rails_helper"

RSpec.describe User do
  subject(:user) { described_class.new(email_address: "a@example.com", display_name: "Test", password: "secret123") }

  it "is valid with email and password" do
    expect(user).to be_valid
  end

  it "normalizes email to lowercase and strips whitespace" do
    user.email_address = "  A@Example.COM "
    expect(user.email_address).to eq("a@example.com")
  end

  it "rejects duplicate emails regardless of case at the database level" do
    user.save!
    dup = described_class.new(email_address: "a@example.com", display_name: "Test", password: "secret123")
    expect { dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "uses UUIDv7 primary keys" do
    user.save!
    expect(user.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end

  describe "profile" do
    it "defaults to the user role and Warsaw time zone" do
      user.save!
      expect(user.reload).to have_attributes(role: "user", time_zone: "Europe/Warsaw")
      expect(user).to be_user
      expect(user).not_to be_admin
    end

    it "requires a display name" do
      user.display_name = " "
      expect(user).not_to be_valid
    end

    it "rejects unknown roles" do
      user.role = "superuser"
      expect(user).not_to be_valid
    end

    it "rejects unknown roles at the database level" do
      user.role = "superuser"
      expect { user.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "rejects unknown time zones" do
      user.time_zone = "Mars/Olympus"
      expect(user).not_to be_valid
    end

    it "answers role predicates" do
      user.role = "creator"
      expect(user).to be_creator
      expect(user).not_to be_user
    end
  end

  describe "goals" do
    it "creates default goals on creation" do
      user.save!
      expect(user.user_goal).to be_persisted
    end

    it "does not save the user when goals cannot be created" do
      allow_any_instance_of(UserGoal).to receive(:valid?).and_return(false)
      expect { user.save! }.to raise_error(ActiveRecord::RecordInvalid)
      expect(described_class.where(email_address: "a@example.com")).to be_empty
    end
  end
end
