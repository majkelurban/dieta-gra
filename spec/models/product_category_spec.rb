require "rails_helper"

RSpec.describe ProductCategory do
  it "uses UUIDv7 ids" do
    expect(create_category.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end

  it "requires a name" do
    expect(described_class.new(name: " ")).not_to be_valid
  end

  it "rejects a duplicate name regardless of case" do
    create_category(name: "Dairy")
    expect(described_class.new(name: "dairy")).not_to be_valid
  end

  it "enforces uniqueness in the database" do
    create_category(name: "Dairy")
    expect { described_class.new(name: "DAIRY").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "squishes the name" do
    expect(described_class.new(name: " Fresh   fruit ").name).to eq("Fresh fruit")
  end

  it "rejects a position outside 0..32767" do
    expect(described_class.new(name: "X", position: -1)).not_to be_valid
    expect(described_class.new(name: "X", position: 32_768)).not_to be_valid
  end

  it "enforces the position range in the database" do
    expect { described_class.new(name: "X", position: -1).save!(validate: false) }
      .to raise_error(ActiveRecord::CheckViolation, /product_categories_position_check/)
  end

  it "blocks a plain delete while products reference it (foreign key)" do
    category = create_category
    Product.create!(product_attributes.merge(category:))
    expect { category.delete }.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it "cannot be destroyed while it has products" do
    category = create_category
    Product.create!(product_attributes.merge(category:))
    expect(category.destroy).to be(false)
    expect(category.errors[:base]).to be_present
  end
end
