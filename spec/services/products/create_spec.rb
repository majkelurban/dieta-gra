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

  it "fails for a duplicate private name" do
    call
    result = call
    expect(result).not_to be_success
    expect(result.product.errors[:name]).to be_present
  end

  it "fails for a duplicate global name" do
    call(as: admin, global: true)
    result = call(as: admin, global: true)
    expect(result).not_to be_success
    expect(result.product.errors[:name]).to be_present
  end

  it "returns a failed result instead of raising when the unique index is hit after validation (race)" do
    call
    allow(Product).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |product| allow(product).to receive(:save).and_raise(ActiveRecord::RecordNotUnique) }
    end
    result = call
    expect(result).not_to be_success
    expect(result.product.errors[:name]).to be_present
  end

  it "fails when the category was deleted in the meantime" do
    allow(Product).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |product| allow(product).to receive(:save).and_raise(ActiveRecord::InvalidForeignKey) }
    end
    result = call
    expect(result).not_to be_success
    expect(result.product.errors[:category]).to be_present
  end

  it "fails without a category" do
    result = described_class.call(user:, category: nil, **product_attributes)
    expect(result).not_to be_success
    expect(result.product.errors[:category]).to be_present
  end

  it "lets only an admin set the usda quality" do
    expect(call(quality: "usda")).not_to be_success
    expect(call(as: admin, quality: "usda")).to be_success
  end

  it "stores the source and defaults to estimate quality" do
    product = call(source: "label").product
    expect(product).to have_attributes(source: "label", quality: "estimate")
  end

  it "accepts counted_in_pieces together with grams_per_piece and refuses it without" do
    egg = call(name: "Egg", counted_in_pieces: true, grams_per_piece: 60).product
    expect(egg).to be_persisted.and have_attributes(counted_in_pieces: true, grams_per_piece: 60)
    result = call(name: "Egg 2", counted_in_pieces: true, grams_per_piece: nil)
    expect(result).not_to be_success
    expect(result.product.errors[:counted_in_pieces]).to be_present
  end

  it "gives a readable message when refusing a global product" do
    result = call(global: true)
    expect(result.product.errors.full_messages.to_sentence).not_to include("Translation missing")
  end
end
