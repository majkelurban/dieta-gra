require "rails_helper"

RSpec.describe Products::Search do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:global) { create_product(owner: nil, name: "Banana") }
  let!(:mine) { create_product(owner: user, name: "My bar") }
  let!(:secret) { create_product(owner: other, name: "Banana secret") }

  it "returns global and own products, never somebody else's" do
    expect(described_class.call(user:).map(&:name)).to eq([ "Banana", "My bar" ])
  end

  it "filters by name, ignoring case, and escapes wildcards" do
    expect(described_class.call(user:, query: "bAN").map(&:name)).to eq([ "Banana" ])
    expect(described_class.call(user:, query: "%").to_a).to be_empty
    expect(described_class.call(user:, query: "_").to_a).to be_empty
  end

  it "caps the limit and handles no user" do
    expect(described_class.call(user:, limit: 1000).to_sql).to include("LIMIT 50")
    expect(described_class.call(user: nil)).to be_empty
  end
end
