require "rails_helper"

RSpec.describe Products::PortionOptions do
  let!(:product) { create_product(owner: nil, kcal_100g: 200, name: "Bar") }

  it "offers the standard amounts with their totals" do
    opts = described_class.call(product:)
    expect(opts.map(&:grams)).to eq([ 50, 100, 150, 200 ])
    expect(opts.map(&:kind).uniq).to eq([ :grams ])
    expect(opts.find { _1.grams == 150 }.totals.kcal).to eq(300)
  end

  it "puts pieces first for products counted in pieces and drops duplicate grams" do
    product.update!(counted_in_pieces: true, grams_per_piece: 100)
    opts = described_class.call(product:)
    expect(opts.map(&:grams)).to eq([ 100, 200, 300, 50, 150 ])
    expect(opts.first).to have_attributes(kind: :piece, count: 1)
  end

  it "adds the packages of the product but not of a brand variant" do
    ProductPackage.create!(product:, name: "Box", grams: 250)
    variant = ProductVariant.create!(product:, brand: "Acme", kcal_100g: 100, protein_100g: 1, fat_100g: 1, carbs_100g: 1, quality: "label")
    ProductPackage.create!(product:, variant:, name: "Acme box", grams: 400)
    opts = described_class.call(product: product.reload)
    expect(opts.map(&:grams)).to include(250)
    expect(opts.map(&:name)).not_to include("Acme box")
    expect(opts.find { _1.grams == 250 }.kind).to eq(:package)
  end

  it "returns nothing without a product" do
    expect(described_class.call(product: nil)).to eq([])
  end
end
