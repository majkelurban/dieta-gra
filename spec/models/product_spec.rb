require "rails_helper"

RSpec.describe Product do
  let(:category) { create_category }
  let!(:user) { create_user }

  def build_product(**overrides) = described_class.new(product_attributes.merge(category:, **overrides))

  it "is valid with the required attributes and defaults to estimate quality" do
    product = build_product
    expect(product).to be_valid
    expect(product.quality).to eq("estimate")
  end

  it "is global without an owner and private with one" do
    expect(build_product).to be_global
    expect(build_product(owner_user: user)).not_to be_global
  end

  describe "scopes" do
    it "returns global products and the user's own, but not other users' products" do
      other = create_user(email_address: "b@example.com")
      global = build_product(name: "Global").tap(&:save!)
      mine = build_product(name: "Mine", owner_user: user).tap(&:save!)
      build_product(name: "Theirs", owner_user: other).save!

      expect(described_class.visible_to(user)).to contain_exactly(global, mine)
      expect(described_class.global).to contain_exactly(global)
    end
  end

  describe "name uniqueness" do
    it "is unique among global products regardless of case" do
      build_product.save!
      expect(build_product(name: "COTTAGE CHEESE")).not_to be_valid
    end

    it "is enforced in the database for global products" do
      build_product.save!
      expect { build_product(name: "cottage cheese").save!(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "is unique per owner, but the same name may exist for another owner or globally" do
      other = create_user(email_address: "b@example.com")
      build_product(owner_user: user).save!
      expect(build_product(owner_user: user)).not_to be_valid
      expect(build_product(owner_user: other)).to be_valid
      expect(build_product).to be_valid
    end

    it "is enforced in the database per owner" do
      build_product(owner_user: user).save!
      expect { build_product(owner_user: user, name: "COTTAGE cheese").save!(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "validations" do
    it "requires a name and the four core nutrients" do
      %i[name kcal_100g protein_100g fat_100g carbs_100g].each do |attr|
        expect(build_product(attr => nil)).not_to be_valid, "expected nil #{attr} to be invalid"
      end
    end

    it "allows the optional fields to be nil" do
      expect(build_product(fiber_100g: nil, density_g_ml: nil, grams_per_piece: nil, source: nil)).to be_valid
    end

    it "is not counted in pieces by default" do
      expect(build_product.counted_in_pieces).to be(false)
    end

    it "needs grams_per_piece to be counted in pieces" do
      product = build_product(counted_in_pieces: true, grams_per_piece: nil)
      expect(product).not_to be_valid
      expect(product.errors[:counted_in_pieces]).to eq([ "needs the average weight of one piece" ])
      expect(build_product(counted_in_pieces: true, grams_per_piece: 60)).to be_valid
      expect(build_product(counted_in_pieces: false, grams_per_piece: nil)).to be_valid
    end

    it "still validates the weight range when counted in pieces" do
      [ 0, 10_001 ].each { |g| expect(build_product(counted_in_pieces: true, grams_per_piece: g)).not_to be_valid }
    end

    it "rejects an unknown quality" do
      expect(build_product(quality: "guess")).not_to be_valid
    end

    {
      kcal_100g: [ -1, 1001 ],
      protein_100g: [ -1, 101 ],
      fat_100g: [ -1, 101 ],
      carbs_100g: [ -1, 101 ],
      fiber_100g: [ -1, 101 ],
      density_g_ml: [ 0, 21 ],
      grams_per_piece: [ 0, 10_001 ]
    }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} = #{value}" do
          product = build_product(attr => value)
          expect(product).not_to be_valid
          expect(product.errors[attr]).to be_present
        end
      end
    end

    it "rejects macros adding up to more than 100 g" do
      product = build_product(protein_100g: 50, fat_100g: 40, carbs_100g: 20)
      expect(product).not_to be_valid
      expect(product.errors.full_messages.to_sentence).not_to include("Translation missing")
    end

    it "accepts macros adding up to exactly 100 g" do
      expect(build_product(protein_100g: 50, fat_100g: 30, carbs_100g: 20)).to be_valid
    end

    it "squishes the name" do
      expect(build_product(name: "  Cottage   cheese ").name).to eq("Cottage cheese")
    end

    it "accepts zero nutrients (water, salt)" do
      expect(build_product(kcal_100g: 0, protein_100g: 0, fat_100g: 0, carbs_100g: 0)).to be_valid
    end
  end

  describe "database constraints" do
    {
      kcal_100g: 1001, protein_100g: -1, fat_100g: 101, carbs_100g: -1,
      fiber_100g: 101, density_g_ml: 0, grams_per_piece: 0, quality: "guess"
    }.each do |attr, value|
      it "rejects #{attr} = #{value.inspect}" do
        product = build_product(attr => value)
        expect { product.save!(validate: false) }
          .to raise_error(ActiveRecord::CheckViolation, /products_#{attr}_check/)
      end
    end
  end

  describe "counted_in_pieces constraint" do
    it "is enforced by the database too" do
      expect { build_product(counted_in_pieces: true, grams_per_piece: nil).save!(validate: false) }
        .to raise_error(ActiveRecord::CheckViolation, /products_counted_in_pieces_check/)
    end

    it "cannot be bypassed by clearing grams_per_piece later" do
      product = build_product(counted_in_pieces: true, grams_per_piece: 60).tap(&:save!)
      expect(product.update(grams_per_piece: nil)).to be(false)
      expect do
        ActiveRecord::Base.transaction(requires_new: true) { product.update_column(:grams_per_piece, nil) }
      end.to raise_error(ActiveRecord::CheckViolation)
    end
  end

  describe ".visible_to" do
    it "raises for a missing user instead of silently leaking" do
      expect { described_class.visible_to(nil) }.to raise_error(NoMethodError)
    end
  end

  describe "removal" do
    it "removes private products when the owner is destroyed" do
      build_product(owner_user: user).save!
      expect { user.destroy }.to change(described_class, :count).by(-1)
    end

    it "removes private products when the owner is deleted without callbacks" do
      build_product(owner_user: user).save!
      expect { User.where(id: user.id).delete_all }.to change(described_class, :count).by(-1)
    end

    it "keeps global products when a user is destroyed" do
      build_product.save!
      expect { user.destroy }.not_to change(described_class, :count)
    end
  end
end
