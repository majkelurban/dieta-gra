require "rails_helper"

RSpec.describe ProductPackage do
  let!(:product) { create_product }

  def build_package(**overrides) = product.packages.build({ name: "Tub 200 g", grams: 200 }.merge(overrides))

  it "uses UUIDv7 ids" do
    package = build_package.tap(&:save!)
    expect(package.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end

  it "is valid with a name and grams; pieces and store are optional" do
    package = build_package
    expect(package).to be_valid
    expect(package).to have_attributes(pieces: nil, store: nil)
  end

  it "squishes the name and turns a blank store into nil" do
    package = build_package(name: "  Tub   200 g ", store: "  ")
    expect(package).to have_attributes(name: "Tub 200 g", store: nil)
  end

  it "requires a product" do
    package = described_class.new(name: "X", grams: 10)
    expect(package).not_to be_valid
    expect(package.errors[:product]).to be_present
  end

  it "limits name and store to 255 characters in the model and the database" do
    expect(build_package(name: "a" * 256)).not_to be_valid
    expect(build_package(store: "a" * 256)).not_to be_valid
    expect { build_package(name: "a" * 256).save!(validate: false) }
      .to raise_error(ActiveRecord::CheckViolation, /product_packages_name_check/)
    expect { build_package(store: "a" * 256).save!(validate: false) }
      .to raise_error(ActiveRecord::CheckViolation, /product_packages_store_check/)
  end

  it "requires a name" do
    expect(build_package(name: " ")).not_to be_valid
  end

  describe "name uniqueness" do
    it "is unique per product regardless of case" do
      build_package.save!
      expect(build_package(name: "TUB 200 G")).not_to be_valid
    end

    it "is enforced in the database" do
      build_package.save!
      expect { build_package(name: "tub 200 g").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same name for another product" do
      build_package.save!
      other = create_product(name: "Skyr")
      expect(other.packages.build(name: "Tub 200 g", grams: 200)).to be_valid
    end
  end

  describe "numeric bounds" do
    {
      grams: [ 0, 100_001 ],
      pieces: [ 0, 10_001 ]
    }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} = #{value}" do
          package = build_package(attr => value)
          expect(package).not_to be_valid
          expect(package.errors[attr]).to be_present
        end
      end
    end

    it "rejects non-integer pieces" do
      expect(build_package(pieces: 1.5)).not_to be_valid
    end

    it "requires grams" do
      expect(build_package(grams: nil)).not_to be_valid
    end

    it "enforces the ranges and a non-blank name in the database" do
      { grams: 0, pieces: 0, name: "  " }.each do |attr, value|
        package = build_package(attr => value)
        expect { package.save!(validate: false) }
          .to raise_error(ActiveRecord::CheckViolation, /product_packages_#{attr}_check/)
      end
    end
  end

  describe "removal" do
    it "is destroyed with the product" do
      build_package.save!
      expect { product.destroy }.to change(described_class, :count).by(-1)
    end

    it "is removed by the database cascade when the product is deleted without callbacks" do
      build_package.save!
      expect { Product.where(id: product.id).delete_all }.to change(described_class, :count).by(-1)
    end
  end
end
