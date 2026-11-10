require "rails_helper"

RSpec.describe Products::AddPackage do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "b@example.com") }
  let!(:admin) { create_user(email_address: "admin@example.com").tap { |u| u.update!(role: "admin") } }
  let(:mine) { create_product(owner: user) }
  let(:global) { create_product(name: "Skyr") }

  def call(product: mine, as: user, **attrs) = described_class.call(user: as, product:, name: "Tub 200 g", grams: 200, **attrs)

  it "adds a package to the user's own product" do
    result = call(pieces: 1, store: "Biedronka")
    expect(result).to be_success
    expect(result.package).to have_attributes(product: mine, name: "Tub 200 g", grams: 200, pieces: 1, store: "Biedronka")
  end

  it "lets an admin add a package to a global product" do
    expect(call(product: global, as: admin)).to be_success
  end

  it "refuses a regular user on a global product and saves nothing" do
    result = nil
    expect { result = call(product: global) }.not_to change(ProductPackage, :count)
    expect(result).not_to be_success
    expect(result.package.errors[:base]).to eq([ "You are not allowed to change packages of this product" ])
  end

  it "does not leave a refused or invalid package in the product's in-memory packages" do
    call(product: global)
    call(product: mine, grams: -1)
    expect(global.packages.to_a).to be_empty
    expect(mine.packages.to_a).to be_empty
  end

  it "refuses a missing user and a missing product without raising" do
    expect(call(as: nil)).not_to be_success
    result = described_class.call(user:, product: nil, name: "X", grams: 1)
    expect(result).not_to be_success
    expect(result.package.errors[:product]).to eq([ "can't be blank" ])
  end

  it "works inside an outer transaction after a failed duplicate" do
    call
    ActiveRecord::Base.transaction do
      allow(ProductPackage).to receive(:new).and_wrap_original do |original, *args|
        original.call(*args).tap { |package| allow(package).to receive(:save).and_raise(ActiveRecord::RecordNotUnique) }
      end
      expect(call).not_to be_success
    end
  end

  it "refuses a user on someone else's private product" do
    expect(call(product: create_product(owner: other, name: "Theirs"))).not_to be_success
  end

  it "ignores attributes outside the package list, such as product_id" do
    result = call(product_id: global.id)
    expect(result.package.product).to eq(mine)
  end

  it "fails with validation errors for invalid data" do
    result = call(grams: -5)
    expect(result).not_to be_success
    expect(result.package.errors[:grams]).to be_present
  end

  it "fails for a duplicate name" do
    call
    result = call
    expect(result).not_to be_success
    expect(result.package.errors[:name]).to be_present
  end

  it "returns a failed result instead of raising when the unique index is hit after validation (race)" do
    call
    allow(ProductPackage).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |package| allow(package).to receive(:save).and_raise(ActiveRecord::RecordNotUnique) }
    end
    result = call
    expect(result).not_to be_success
    expect(result.package.errors[:name]).to eq([ "has already been taken" ])
  end

  it "fails when the product was deleted in the meantime" do
    allow(ProductPackage).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |package| allow(package).to receive(:save).and_raise(ActiveRecord::InvalidForeignKey) }
    end
    result = call
    expect(result).not_to be_success
    expect(result.package.errors[:product]).to be_present
  end
end
