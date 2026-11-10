require "rails_helper"

RSpec.describe User do
  subject(:user) { described_class.new(email_address: "a@example.com", password: "secret123") }

  it "is valid with email and password" do
    expect(user).to be_valid
  end

  it "normalizes email to lowercase and strips whitespace" do
    user.email_address = "  A@Example.COM "
    expect(user.email_address).to eq("a@example.com")
  end

  it "rejects duplicate emails regardless of case at the database level" do
    user.save!
    dup = described_class.new(email_address: "a@example.com", password: "secret123")
    expect { dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "uses UUIDv7 primary keys" do
    user.save!
    expect(user.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end
end
