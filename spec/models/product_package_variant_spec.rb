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
