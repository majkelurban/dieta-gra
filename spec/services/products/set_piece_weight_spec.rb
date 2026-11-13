require "rails_helper"

RSpec.describe Products::SetPieceWeight do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "b@example.com") }
  let(:mine) { create_product(owner: user, name: "Roll") }
  let(:global) { create_product(name: "Egg") }

  def call(product: global, as: user, grams: BigDecimal("60")) = described_class.call(user: as, product:, grams_per_piece: grams)

  it "sets the weight on the owner's private product and counts it in pieces" do
    expect(call(product: mine)).to be_success
    expect(mine.reload).to have_attributes(grams_per_piece: 60, counted_in_pieces: true)
  end

  it "stores a suggestion for a global product and leaves the product alone" do
    result = call
    expect(result).to be_success
    expect(result.suggestion).to have_attributes(user:, product: global, grams: 60)
    expect(global.reload.grams_per_piece).to be_nil
  end

  it "overwrites the user's earlier suggestion" do
    call
    expect { call(grams: BigDecimal("55")) }.not_to change(ProductPieceSuggestion, :count)
    expect(ProductPieceSuggestion.find_by(user:, product: global).grams).to eq(55)
  end

  it "keeps suggestions of different users apart" do
    call
    call(as: other, grams: BigDecimal("70"))
    expect(ProductPieceSuggestion.where(product: global).pluck(:grams)).to contain_exactly(60, 70)
  end

  it "refuses someone else's private product and saves nothing" do
    theirs = create_product(owner: other, name: "Secret")
    expect { expect(call(product: theirs)).not_to be_success }.not_to change(ProductPieceSuggestion, :count)
    expect(theirs.reload.grams_per_piece).to be_nil
  end

  it "refuses invalid weights" do
    [ 0, -1, 10_001, nil ].each { |g| expect(call(grams: g)).not_to be_success }
    expect(call(product: mine, grams: 0)).not_to be_success
    expect(mine.reload.counted_in_pieces).to be(false)
  end

  it "refuses a missing user and a missing product without raising" do
    expect(call(as: nil)).not_to be_success
    expect(described_class.call(user:, product: nil, grams_per_piece: 1)).not_to be_success
  end
end

RSpec.describe Products::PieceWeight do
  let!(:user) { create_user }
  let(:global) { create_product(name: "Egg") }

  it "prefers the product's own weight, then the user's suggestion, else nil" do
    expect(described_class.call(user:, product: global)).to be_nil
    Products::SetPieceWeight.call(user:, product: global, grams_per_piece: BigDecimal("60"))
    expect(described_class.call(user:, product: global)).to eq(60)
    expect(described_class.call(user: create_user(email_address: "b@example.com"), product: global)).to be_nil
    global.update!(grams_per_piece: 50, counted_in_pieces: true)
    expect(described_class.call(user:, product: global)).to eq(50)
  end
end
