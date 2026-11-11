require "rails_helper"

RSpec.describe ProductPackage, "with variants" do
  let!(:skyr) { create_product(name: "Skyr") }
  let!(:lidl) { create_variant(product: skyr, brand: "Lidl") }
  let!(:piatnica) { create_variant(product: skyr, brand: "Piatnica") }

  it "allows the same package name on the product and on different variants" do
    [ nil, lidl, piatnica ].each { |v| described_class.create!(product: skyr, variant: v, name: "Tub", grams: 150) }
    expect(described_class.count).to eq(3)
  end

  it "keeps the name unique within the same variant, in model and database" do
    described_class.create!(product: skyr, variant: lidl, name: "Tub", grams: 150)
    expect(described_class.new(product: skyr, variant: lidl, name: "tub", grams: 1)).not_to be_valid
    expect { described_class.new(product: skyr, variant: lidl, name: "tub", grams: 1).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    described_class.create!(product: skyr, name: "Tub", grams: 150)
    expect { described_class.new(product: skyr, name: "TUB", grams: 1).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "refuses a variant of another product" do
    milk = create_product(name: "Milk")
    expect(described_class.new(product: milk, variant: lidl, name: "Tub", grams: 150)).not_to be_valid
  end
end

RSpec.describe Products::AddPackage, "with a variant" do
  let!(:user) { create_user }
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:skyr) { create_product(name: "Skyr") }
  let!(:mine) { create_variant(product: skyr, owner: user, brand: "Mine") }
  let!(:shared) { create_variant(product: skyr, brand: "Shared") }

  def call(as:, variant:) = described_class.call(user: as, product: skyr, variant:, name: "Tub", grams: 150)

  it "lets the owner add a package to a private variant of a global product" do
    expect(call(as: user, variant: mine).package).to have_attributes(variant_id: mine.id, product_id: skyr.id)
  end

  it "lets a creator add to a global variant, but not a regular user" do
    expect(call(as: creator, variant: shared)).to be_success
    result = call(as: user, variant: shared)
    expect(result.package.errors[:base]).to be_present
  end

  it "refuses someone else's private variant and a variant of another product" do
    expect(call(as: creator, variant: mine).package.errors[:variant]).to be_present
    other = create_variant(product: create_product(name: "Milk"), brand: "X")
    expect(call(as: creator, variant: other).package.errors[:variant]).to be_present
    expect(ProductPackage.count).to eq(0)
  end
end
