require "rails_helper"

RSpec.describe Products::AddVariant do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "b@example.com") }
  let!(:admin) { create_user(email_address: "admin@example.com").tap { |u| u.update!(role: "admin") } }
  let(:global) { create_product(name: "Skyr") }

  def call(product: global, as: user, **attrs) = described_class.call(user: as, product:, **variant_attributes, **attrs)

  it "adds a private variant to a global product, owned by the caller" do
    result = call(ean: "5900000000017")
    expect(result).to be_success
    expect(result.variant).to have_attributes(product: global, owner_user_id: user.id, brand: "Piatnica", ean: "5900000000017", quality: "label")
  end

  it "adds a variant to the user's own product" do
    expect(call(product: create_product(owner: user, name: "Mine"))).to be_success
  end

  it "ignores ownership and unknown keys passed in attributes" do
    result = call(owner_user_id: other.id, product_id: "x", bogus: 1)
    expect(result).to be_success
    expect(result.variant.owner_user_id).to eq(user.id)
  end

  it "lets a creator or an admin add a global variant and refuses a regular user" do
    creator = create_user(email_address: "c@example.com", role: "creator")
    expect(call(as: creator, global: true, brand: "C").variant).to be_global
    expect(call(as: admin, global: true).variant).to be_global
    result = nil
    expect { result = call(global: true, brand: "Other") }.not_to change(ProductVariant, :count)
    expect(result.variant.errors[:base]).to eq([ "Only creators and admins can add a global variant" ])
  end

  it "refuses nil user, nil product, invisible product, and deleted product" do
    expect(described_class.call(user: nil, product: global, **variant_attributes)).not_to be_success
    expect(call(product: nil).variant.errors[:product]).to be_present
    theirs = create_product(owner: other, name: "Theirs")
    expect(call(product: theirs).variant.errors[:product]).to be_present
    stale = Product.find(global.id)
    Product.where(id: global.id).delete_all
    expect(call(product: stale).variant.errors[:product]).to be_present
    expect(ProductVariant.count).to eq(0)
  end

  it "reports validation errors and duplicates" do
    expect(call(kcal_100g: -1)).not_to be_success
    expect(call(protein_100g: 60, fat_100g: 30, carbs_100g: 20).variant.errors[:base]).to be_present
    call
    expect(call.variant.errors[:brand]).to be_present
  end

  it "reports a race on the unique index as taken" do
    call
    allow_any_instance_of(ProductVariant).to receive(:valid?).and_return(true)
    result = call
    expect(result).not_to be_success
    expect(result.variant.errors[:brand]).to be_present
    expect(ProductVariant.count).to eq(1)
  end

  it "reports a duplicate EAN" do
    call(ean: "5900000000017")
    result = call(brand: "Other", ean: "5900000000017")
    expect(result).not_to be_success
  end
end

RSpec.describe Products::AddVariant, "edge cases" do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:user) { create_user }

  it "refuses a global variant on a private product" do
    mine = create_product(owner: creator, name: "Mine")
    result = described_class.call(user: creator, product: mine, global: true, **variant_attributes)
    expect(result.variant.errors[:base]).to eq([ "A global variant cannot be added to a private product" ])
    expect(ProductVariant.count).to eq(0)
  end

  it "reports a duplicate EAN on ean and a duplicate identity on brand" do
    skyr = create_product(name: "Skyr")
    described_class.call(user:, product: skyr, **variant_attributes(ean: "5900000000017"))
    ean = described_class.call(user:, product: skyr, **variant_attributes(brand: "Other", ean: "5900000000017"))
    expect(ean.variant.errors[:ean]).to eq([ "already exists" ])
    brand = described_class.call(user:, product: skyr, **variant_attributes)
    expect(brand.variant.errors[:brand]).to be_present
    expect(ProductVariant.count).to eq(1)
  end

  it "maps a unique-index race to ean or brand" do
    skyr = create_product(name: "Skyr")
    allow_any_instance_of(ProductVariant).to receive(:save).and_raise(ActiveRecord::RecordNotUnique, "index_product_variants_on_global_ean")
    expect(described_class.call(user: creator, product: skyr, global: true, **variant_attributes).variant.errors[:ean]).to be_present
  end
end
