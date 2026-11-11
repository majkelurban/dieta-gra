require "rails_helper"

RSpec.describe ProductVariant do
  let!(:user) { create_user }
  let!(:skyr) { create_product(name: "Skyr") }

  def build(**o) = described_class.new(variant_attributes(**o).merge(product: skyr))

  it "is valid, uses UUIDv7, defaults quality to label and normalizes text" do
    v = build(brand: "  Piatnica  ", name: " ", ean: "5900 0000 00017").tap(&:save!)
    expect(v).to have_attributes(brand: "Piatnica", name: nil, ean: "5900000000017", quality: "label")
    expect(v.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
    expect(v).to be_global
  end

  {
    brand: " ", ean: "abc", kcal_100g: 1001, protein_100g: -1, fat_100g: 101, carbs_100g: 101,
    fiber_100g: -1, sugars_100g: 101, saturated_fat_100g: -1, salt_100g: 101, quality: "usda"
  }.each do |attr, value|
    it "rejects #{attr} = #{value.inspect} in model and database" do
      expect(build(attr => value)).not_to be_valid
      expect { build(attr => value).save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /product_variants_#{attr}_check/)
    end
  end

  it "rejects macros adding up to more than 100 g" do
    expect(build(protein_100g: 60, fat_100g: 30, carbs_100g: 20)).not_to be_valid
  end

  it "keeps (product, brand, name) unique per scope, case-insensitively, name optional" do
    build(name: nil).save!
    expect(build(name: nil, brand: "PIATNICA")).not_to be_valid
    expect { build(name: nil, brand: "piatnica").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(build(name: "Other")).to be_valid
    mine = build(owner_user: user, name: nil)
    expect(mine).to be_valid
  end

  it "keeps EAN unique in the global catalog, but allows the same EAN privately" do
    build(ean: "5900000000017").save!
    expect { build(brand: "Other", ean: "5900000000017").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect { build(brand: "Mine", ean: "5900000000017", owner_user: user).save! }.not_to raise_error
  end

  it "is deleted with the product and with the owner; packages go with the variant" do
    v = build.tap(&:save!)
    ProductPackage.create!(product: skyr, variant: v, name: "150 g", grams: 150)
    expect { Product.where(id: skyr.id).delete_all }.to change(described_class, :count).by(-1).and change(ProductPackage, :count).by(-1)
    other = create_product(name: "Milk")
    create_variant(product: other, owner: user)
    expect { User.where(id: user.id).delete_all }.to change(described_class, :count).by(-1)
  end

  it "scopes visibility" do
    other = create_user(email_address: "o@example.com")
    g = build.tap(&:save!)
    m = create_variant(product: skyr, owner: user, brand: "Mine")
    create_variant(product: skyr, owner: other, brand: "Theirs")
    expect(described_class.visible_to(user)).to contain_exactly(g, m)
  end
end
