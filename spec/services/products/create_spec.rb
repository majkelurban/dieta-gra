require "rails_helper"

RSpec.describe Products::Create do
  let(:category) { create_category }
  let!(:user) { create_user }
  let!(:admin) { create_user(email_address: "admin@example.com").tap { |u| u.update!(role: "admin") } }

  def call(as: user, **options) = described_class.call(user: as, category:, **product_attributes, **options)

  it "creates a private product owned by the user" do
    result = call
    expect(result).to be_success
    expect(result.product).to have_attributes(owner_user: user, category: category, name: "Cottage cheese")
  end

  it "lets an admin create a global product" do
    result = call(as: admin, global: true)
    expect(result).to be_success
    expect(result.product).to be_global
  end

  it "refuses a global product from a regular user and saves nothing" do
    result = nil
    expect { result = call(global: true) }.not_to change(Product, :count)
    expect(result).not_to be_success
    expect(result.product.errors[:base]).to be_present
  end

  it "ignores attributes outside the catalog list, such as an owner" do
    other = create_user(email_address: "b@example.com")
    result = call(owner_user_id: other.id)
    expect(result.product.owner_user).to eq(user)
  end

  it "fails with validation errors for invalid data" do
    result = call(kcal_100g: -5)
    expect(result).not_to be_success
    expect(result.product.errors[:kcal_100g]).to be_present
  end

  it "fails for a duplicate name without raising, even when validation misses it (race)" do
    call
    allow_any_instance_of(Product).to receive(:valid?).and_return(true)
    result = call
    expect(result).not_to be_success
    expect(result.product.errors[:name]).to be_present
  end
end
