require "rails_helper"

RSpec.describe Recipe do
  let!(:author) { create_user }

  def build_recipe(**overrides) = described_class.new(recipe_attributes(**overrides).merge(author:))

  it "uses UUIDv7 ids" do
    expect(build_recipe.tap(&:save!).id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end

  it "is valid with a name and meal type, with sensible defaults" do
    recipe = build_recipe
    expect(recipe).to be_valid
    expect(recipe).to have_attributes(batch_servings: 1, quality: "estimate", visibility: "private", prep_minutes: nil)
  end

  it "requires an author" do
    recipe = described_class.new(recipe_attributes)
    expect(recipe).not_to be_valid
    expect(recipe.errors[:author]).to be_present
  end

  it "squishes the name and turns a blank source into nil" do
    recipe = build_recipe(name: "  Overnight   oats ", source: "  ")
    expect(recipe).to have_attributes(name: "Overnight oats", source: nil)
  end

  describe "name uniqueness" do
    it "is unique per author regardless of case" do
      build_recipe.save!
      expect(build_recipe(name: "OVERNIGHT OATS")).not_to be_valid
    end

    it "is enforced in the database" do
      build_recipe.save!
      expect { build_recipe(name: "overnight oats").save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same name for another author" do
      other = create_user(email_address: "b@example.com")
      build_recipe.save!
      expect(described_class.new(recipe_attributes.merge(author: other))).to be_valid
    end
  end

  describe "validations" do
    it "requires a name and a known meal type, quality and visibility" do
      expect(build_recipe(name: " ")).not_to be_valid
      expect(build_recipe(meal_type: "brunch")).not_to be_valid
      expect(build_recipe(quality: "guess")).not_to be_valid
      expect(build_recipe(visibility: "friends")).not_to be_valid
    end

    {
      batch_servings: [ 0, 101 ],
      prep_minutes: [ -1, 10_001 ]
    }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} = #{value}" do
          recipe = build_recipe(attr => value)
          expect(recipe).not_to be_valid
          expect(recipe.errors[attr]).to be_present
        end
      end
    end

    it "rejects non-integer batch servings and prep time" do
      expect(build_recipe(batch_servings: 1.5)).not_to be_valid
      expect(build_recipe(prep_minutes: 2.5)).not_to be_valid
    end

    it "accepts zero prep minutes and nil optional fields" do
      expect(build_recipe(prep_minutes: 0, source_text: nil, source: nil, notes: nil)).to be_valid
    end

    it "limits text lengths" do
      expect(build_recipe(name: "a" * 256)).not_to be_valid
      expect(build_recipe(source: "a" * 256)).not_to be_valid
      expect(build_recipe(source_text: "a" * 50_001)).not_to be_valid
      expect(build_recipe(notes: "a" * 20_001)).not_to be_valid
    end
  end

  describe "database constraints" do
    {
      name: " ", meal_type: "brunch", batch_servings: 0, prep_minutes: -1, source_text: "a" * 50_001,
      source: "a" * 256, quality: "guess", notes: "a" * 20_001, visibility: "friends"
    }.each do |attr, value|
      it "rejects #{attr} = #{value.to_s[0, 12].inspect}" do
        expect { build_recipe(attr => value).save!(validate: false) }
          .to raise_error(ActiveRecord::CheckViolation, /recipes_#{attr}_check/)
      end
    end
  end

  describe ".visible_to" do
    it "returns public recipes and the user's own, never somebody else's private ones" do
      creator = create_user(email_address: "c@example.com", role: "creator")
      pub = create_recipe(author: creator, name: "Public", visibility: "public")
      create_recipe(author: creator, name: "Hidden")
      mine = create_recipe(author: author, name: "Mine")

      expect(described_class.visible_to(author)).to contain_exactly(pub, mine)
      expect(described_class.public_recipes).to contain_exactly(pub)
    end
  end

  describe ".visible_to (extra cases)" do
    let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
    let!(:public_one) { create_recipe(author: creator, name: "Public", visibility: "public") }
    let!(:hidden) { create_recipe(author: creator, name: "Hidden") }
    let!(:mine) { create_recipe(author: author, name: "Mine") }

    it "returns only public recipes for a guest (nil user)" do
      expect(described_class.visible_to(nil)).to contain_exactly(public_one)
    end

    it "keeps the boundary when combined with other scopes and joins" do
      expect(described_class.where(meal_type: "breakfast").visible_to(author)).to contain_exactly(public_one, mine)
      expect(described_class.joins(:author).visible_to(author)).to contain_exactly(public_one, mine)
      expect(described_class.visible_to(author)).not_to include(hidden)
    end

    it "shows a creator's private recipe only to that creator, not even to an admin" do
      admin = create_user(email_address: "admin@example.com", role: "admin")
      expect(described_class.visible_to(admin)).to contain_exactly(public_one)
    end
  end

  describe "removal" do
    it "is destroyed with the author" do
      build_recipe.save!
      expect { author.destroy }.to change(described_class, :count).by(-1)
    end

    it "is removed by the database cascade when the author is deleted without callbacks" do
      build_recipe.save!
      expect { User.where(id: author.id).delete_all }.to change(described_class, :count).by(-1)
    end
  end
end
