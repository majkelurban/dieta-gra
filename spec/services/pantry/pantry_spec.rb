require "rails_helper"

RSpec.describe "Pantry" do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:egg) { create_product(name: "Egg", grams_per_piece: 60, counted_in_pieces: true) }

  describe Pantry::AddItem do
    def call(**a) = described_class.call(user:, product: chicken, grams: 500, **a)

    it "adds grams for a normal product" do
      r = call
      expect(r).to be_success
      expect(r.item).to have_attributes(user:, product: chicken, unit: "g", quantity: 500)
    end

    it "adds pieces for a product counted in pieces" do
      r = described_class.call(user:, product: egg, pieces: 10)
      expect(r.item).to have_attributes(unit: "piece", quantity: 10)
    end

    it "adds to the existing row instead of duplicating" do
      call
      r = call(grams: 250.5)
      expect(PantryItem.count).to eq(1)
      expect(r.item.quantity).to eq(750.5)
    end

    it "sums batches with the same expiry and keeps different dates as separate batches" do
      call(grams: 100, expires_on: "2026-12-01", note: "freezer")
      same = call(grams: 50, expires_on: Date.new(2026, 12, 1))
      expect(same.item).to have_attributes(quantity: 150, note: "freezer")
      later = call(grams: 70, expires_on: Date.new(2026, 12, 28))
      undated = call(grams: 5)
      expect(PantryItem.count).to eq(3)
      expect([ later.item.quantity, undated.item.expires_on ]).to eq([ 70, nil ])
      expect(call(grams: 5).item.quantity).to eq(10)
    end

    it "refuses the wrong unit, both units, none, and bad amounts" do
      [ { product: egg, grams: 100 }, { product: chicken, pieces: 3 }, { product: chicken, grams: 5, pieces: 1 }, { product: chicken } ].each do |args|
        expect(described_class.call(user:, **args)).not_to be_success
      end
      [ 0, -5, "5", Float::NAN, Float::INFINITY, nil, 1_000_001 ].each do |bad|
        expect(call(grams: bad)).not_to be_success
      end
      expect(PantryItem.count).to eq(0)
    end

    it "rounds to two places" do
      expect(call(grams: 10.456).item.quantity).to eq(10.46)
    end

    it "refuses a total above the limit" do
      call(grams: 900_000)
      expect(call(grams: 200_000)).not_to be_success
      expect(PantryItem.first.quantity).to eq(900_000)
    end

    it "refuses invisible and deleted products, and missing input" do
      theirs = create_product(owner: other, name: "Theirs")
      r = described_class.call(user:, product: theirs, grams: 100)
      expect(r.item.errors[:base]).to eq([ "This item is not available to you" ])
      expect(described_class.call(user:, product: Product.new(id: SecureRandom.uuid), grams: 100)).not_to be_success
      expect(described_class.call(user: nil, product: chicken, grams: 100)).not_to be_success
      expect(described_class.call(user:, product: nil, grams: 100)).not_to be_success
    end

    it "refuses a bad expiry date and saves nothing" do
      expect(call(expires_on: "nope")).not_to be_success
      expect(call(expires_on: Time.current)).not_to be_success
      expect(PantryItem.count).to eq(0)
    end

    it "keeps the row's own unit when the product's flag changes later, in both directions" do
      call
      chicken.update!(grams_per_piece: 100, counted_in_pieces: true)
      expect(described_class.call(user:, product: chicken, pieces: 2)).not_to be_success
      r = described_class.call(user:, product: chicken, grams: 100)
      expect(r).to be_success
      expect(PantryItem.first).to have_attributes(unit: "g", quantity: 600)
      described_class.call(user:, product: egg, pieces: 4)
      egg.update_columns(counted_in_pieces: false)
      expect(described_class.call(user:, product: egg, pieces: 1).item.quantity).to eq(5)
      expect(described_class.call(user:, product: egg, grams: 10)).not_to be_success
    end

    it "refuses a total above the cap with a clear message and leaves the row alone" do
      call(grams: 999_999)
      r = call(grams: 2)
      expect(r.item.errors[:base]).to eq([ "The total quantity would be too large" ])
      expect(call(grams: 1)).to be_success
      expect(PantryItem.first.quantity).to eq(1_000_000)
    end

    it "retries when two first adds race on the unique index" do
      # The other request already created the row, but our first read does not see it and our save
      # goes straight to the unique index (validations skipped, as they would pass in a real race).
      PantryItem.insert!({ user_id: user.id, product_id: chicken.id, unit: "g", quantity: 100 })
      blind = true
      allow(PantryItem).to receive(:lock).and_wrap_original do |m, *args|
        blind ? (blind = false; PantryItem.none) : m.call(*args)
      end
      allow_any_instance_of(PantryItem).to receive(:save).and_wrap_original { |m, *_| m.call(validate: false) }
      r = call
      expect(r).to be_success
      expect(PantryItem.count).to eq(1)
      expect(PantryItem.first.quantity).to eq(600)
    end

    it "gives up with a message when the race repeats" do
      allow_any_instance_of(PantryItem).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)
      r = call
      expect(r).not_to be_success
      expect(r.item.errors[:product]).to eq([ "is already in the pantry" ])
    end

    it "gives readable messages for a bad expiry and a missing user or product" do
      expect(call(expires_on: "nope").item.errors[:expires_on]).to eq([ "is not a valid date" ])
      expect(described_class.call(user: nil, product: chicken, grams: 1).item.errors[:user]).to be_present
    end

    it "handles a product deleted between the lookup and the save" do
      allow_any_instance_of(PantryItem).to receive(:save).and_raise(ActiveRecord::InvalidForeignKey)
      r = call
      expect(r.item.errors[:base]).to eq([ "This item no longer exists" ])
    end
  end

  describe Pantry::SetQuantity do
    let!(:item) { Pantry::AddItem.call(user:, product: chicken, grams: 500, note: "a").item }

    it "sets the quantity, also to zero, and keeps the row" do
      expect(described_class.call(user:, item:, grams: 120)).to be_success
      expect(item.reload.quantity).to eq(120)
      expect(described_class.call(user:, item:, grams: 0)).to be_success
      expect(item.reload.quantity).to eq(0)
    end

    it "updates expiry and note only when given" do
      described_class.call(user:, item:, grams: 100, expires_on: "2026-12-24")
      expect(item.reload).to have_attributes(expires_on: Date.new(2026, 12, 24), note: "a")
      described_class.call(user:, item:, grams: 100, note: "b")
      expect(item.reload.note).to eq("b")
    end

    it "keeps the expiry when none is given, clears it on request, and takes blank as unchanged" do
      described_class.call(user:, item:, grams: 100, expires_on: "2026-12-24")
      described_class.call(user:, item:, grams: 90)
      described_class.call(user:, item:, grams: 90, expires_on: "")
      expect(item.reload.expires_on).to eq(Date.new(2026, 12, 24))
      described_class.call(user:, item:, grams: 90, clear_expiry: true)
      expect(item.reload.expires_on).to be_nil
    end

    it "rounds and respects the cap boundary" do
      expect(described_class.call(user:, item:, grams: 1_000_000)).to be_success
      expect(described_class.call(user:, item:, grams: 1_000_000.004)).to be_success
      expect(described_class.call(user:, item:, grams: 1_000_000.01)).not_to be_success
    end

    it "still works on a row whose product was flagged as pieces later" do
      chicken.update!(grams_per_piece: 100, counted_in_pieces: true)
      expect(described_class.call(user:, item:, grams: 300, note: "x")).to be_success
      expect(described_class.call(user:, item:, pieces: 3)).not_to be_success
      expect(item.reload).to have_attributes(unit: "g", quantity: 300, note: "x")
    end

    it "refuses the wrong unit, negative amounts, another user's row and missing input" do
      expect(described_class.call(user:, item:, pieces: 3)).not_to be_success
      expect(described_class.call(user:, item:, grams: -1)).not_to be_success
      expect(described_class.call(user:, item:, grams: 5, expires_on: "x")).not_to be_success
      expect(described_class.call(user: other, item:, grams: 5)).not_to be_success
      expect(described_class.call(user: nil, item:, grams: 5)).not_to be_success
      expect(described_class.call(user:, item: nil, grams: 5)).not_to be_success
      expect(item.reload.quantity).to eq(500)
    end

    it "gives a failed Result when the row was deleted meanwhile" do
      stale = PantryItem.find(item.id)
      PantryItem.where(id: item.id).delete_all
      r = described_class.call(user:, item: stale, grams: 5)
      expect(r.item.errors[:base]).to eq([ "This pantry item does not exist" ])
    end
  end

  describe Pantry::RemoveItem do
    let!(:item) { Pantry::AddItem.call(user:, product: chicken, grams: 500).item }

    it "removes the row of the owner only" do
      expect(described_class.call(user: other, item:)).not_to be_success
      expect { described_class.call(user:, item:) }.to change(PantryItem, :count).by(-1)
    end

    it "reports a row that is already gone" do
      stale = PantryItem.find(item.id)
      PantryItem.where(id: item.id).delete_all
      expect(described_class.call(user:, item: stale)).not_to be_success
    end
  end
end
