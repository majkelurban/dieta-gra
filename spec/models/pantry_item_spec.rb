require "rails_helper"

RSpec.describe PantryItem do
  let!(:user) { create_user }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:egg) { create_product(name: "Egg", grams_per_piece: 60, counted_in_pieces: true) }

  def build_item(**o) = described_class.new({ user:, product: chicken, unit: "g", quantity: 500 }.merge(o))

  it "is valid with grams for a normal product and pieces for a counted one" do
    expect(build_item).to be_valid
    expect(build_item(product: egg, unit: "piece", quantity: 10)).to be_valid
    expect(build_item(product: egg, unit: "piece")).to be_pieces
  end

  it "refuses a unit that does not match the product" do
    expect(build_item(product: egg, unit: "g")).not_to be_valid
    expect(build_item(unit: "piece")).not_to be_valid
    expect(build_item(unit: "kg")).not_to be_valid
  end

  it "checks the unit against the product only on create" do
    item = build_item.tap(&:save!)
    chicken.update!(grams_per_piece: 100, counted_in_pieces: true)
    item.note = "still editable"
    expect(item.save).to be(true)
  end

  it "is removed through user.pantry_items" do
    build_item.save!
    expect { user.pantry_items.destroy_all }.to change(described_class, :count).by(-1)
  end

  it "validates quantity and note, and squishes the note" do
    expect(build_item(quantity: -1)).not_to be_valid
    expect(build_item(quantity: 0)).to be_valid
    expect(build_item(quantity: 1_000_001)).not_to be_valid
    expect(build_item(note: "a" * 501)).not_to be_valid
    expect(build_item(note: "  half   open ").note).to eq("half open")
    expect(build_item(note: "  ").note).to be_nil
  end

  it "allows one row per user and product" do
    build_item.save!
    expect(build_item).not_to be_valid
    expect { build_item.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(build_item(user: create_user(email_address: "o@example.com"))).to be_valid
  end

  it "goes away with the user and with the product" do
    build_item.save!
    build_item(product: egg, unit: "piece", quantity: 3).save!
    expect { egg.destroy }.to change(described_class, :count).by(-1)
    expect { user.destroy }.to change(described_class, :count).by(-1)
  end

  describe "database constraints" do
    { unit: "kg", quantity: -1, note: "a" * 501 }.each do |attr, value|
      it "rejects #{attr} = #{value.to_s[0, 8].inspect}" do
        expect { build_item(attr => value).save!(validate: false) }
          .to raise_error(ActiveRecord::CheckViolation, /pantry_items_#{attr}_check/)
      end
    end
  end
end
