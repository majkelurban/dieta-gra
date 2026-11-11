require "rails_helper"

RSpec.describe Products::CreateWithVariant do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:user) { create_user }
  let!(:admin) { create_user(email_address: "admin@example.com", role: "admin") }
  let(:category) { create_category }

  def call(as: creator, product: product_attributes(name: "Skyr"), variant: variant_attributes, **rest)
    described_class.call(user: as, category:, product:, variant:, **rest)
  end

  it "creates a global product with a global variant" do
    result = call
    expect(result).to be_success
    expect(result.product).to be_global
    expect(result.variant).to have_attributes(product: result.product, owner_user_id: nil, brand: "Piatnica")
  end

  it "lets an admin do it and refuses a regular user, saving nothing" do
    expect(call(as: admin)).to be_success
    expect { @r = call(as: user, product: product_attributes(name: "Other")) }.not_to change(Product, :count)
    expect(@r.product.errors[:base]).to be_present
    expect(call(as: nil, product: product_attributes(name: "X"))).not_to be_success
  end

  it "only lets an admin mark usda" do
    expect(call(product: product_attributes(name: "A", quality: "usda")).product.errors[:quality]).to be_present
    expect(call(as: admin, product: product_attributes(name: "B", quality: "usda"))).to be_success
  end

  it "rolls the product back when the variant is invalid" do
    result = nil
    expect { result = call(variant: variant_attributes(kcal_100g: -1)) }.not_to change(Product, :count)
    expect(result).not_to be_success
  end

  it "fails when the global product already exists" do
    create_product(name: "Skyr")
    result = call
    expect(result).not_to be_success
    expect(ProductVariant.count).to eq(0)
  end

  it "ignores ownership keys" do
    r = call(product: product_attributes(name: "Z").merge(owner_user_id: user.id), variant: variant_attributes.merge(owner_user_id: user.id))
    expect([ r.product.owner_user_id, r.variant.owner_user_id ]).to eq([ nil, nil ])
  end

  it "passes counted_in_pieces through and rolls everything back without a piece weight" do
    ok = call(product: product_attributes(name: "Egg", counted_in_pieces: true, grams_per_piece: 60))
    expect(ok).to be_success
    expect(ok.product).to have_attributes(counted_in_pieces: true, grams_per_piece: 60)
    expect do
      bad = call(product: product_attributes(name: "Egg 2", counted_in_pieces: true, grams_per_piece: nil))
      expect(bad).not_to be_success
    end.not_to change { [ Product.count, ProductVariant.count ] }
  end
end

RSpec.describe Products::CreateWithVariant, "failures" do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let(:category) { create_category }

  it "leaves nothing and puts the variant errors on the variant" do
    result = described_class.call(user: creator, category:, product: product_attributes(name: "Skyr"), variant: variant_attributes(kcal_100g: -1))
    expect(result).not_to be_success
    expect(result.product).not_to be_persisted
    expect(result.variant.errors[:kcal_100g]).to be_present
    expect(result.product.errors[:base]).to eq([ "The variant is invalid" ])
    expect([ Product.count, ProductVariant.count ]).to eq([ 0, 0 ])
  end

  it "reports a duplicate global EAN on the variant, not as a product name" do
    skyr = create_product(name: "Skyr")
    create_variant(product: skyr, ean: "5900000000017")
    result = described_class.call(user: creator, category:, product: product_attributes(name: "Milk"), variant: variant_attributes(brand: "B", ean: "5900000000017"))
    expect(result).not_to be_success
    expect(result.variant.errors[:ean]).to be_present
    expect(Product.where(name: "Milk")).to be_empty
  end

  it "reports an existing product name on the product" do
    create_product(name: "Skyr")
    result = described_class.call(user: creator, category:, product: product_attributes(name: "Skyr"), variant: variant_attributes)
    expect(result.product.errors[:name]).to be_present
  end
end
