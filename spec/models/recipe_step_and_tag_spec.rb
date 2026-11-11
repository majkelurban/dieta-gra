require "rails_helper"

RSpec.describe "RecipeStep and RecipeTag" do
  let!(:author) { create_user }
  let!(:recipe) { create_recipe(author:) }

  describe RecipeStep do
    def build_step(**o) = described_class.new({ recipe:, position: 0, body: "Mix" }.merge(o))

    it "uses UUIDv7 ids and defaults hands_on to true" do
      step = build_step.tap(&:save!)
      expect(step.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
      expect(step).to have_attributes(hands_on: true, minutes: nil)
    end

    { position: [ -1, 1000 ], minutes: [ -1, 10_001 ], body: [ " ", "a" * 5001 ] }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} = #{value.to_s[0, 6].inspect}, in the model and the database" do
          expect(build_step(attr => value)).not_to be_valid
          expect { build_step(attr => value).save!(validate: false) }
            .to raise_error(ActiveRecord::CheckViolation, /recipe_steps_#{attr}_check/)
        end
      end
    end

    it "rejects a nil hands_on" do
      expect(build_step(hands_on: nil)).not_to be_valid
    end

    it "keeps positions unique per recipe (model and index) and ordered" do
      build_step.save!
      expect(build_step).not_to be_valid
      expect { build_step.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
      build_step(position: -0 + 1, body: "Bake").save!
      expect(recipe.reload.steps.map(&:body)).to eq(%w[Mix Bake])
    end

    it "is removed with the recipe (destroy and cascade)" do
      build_step.save!
      expect { recipe.destroy }.to change(described_class, :count).by(-1)
      other = create_recipe(author:, name: "Two")
      described_class.create!(recipe: other, position: 0, body: "x")
      expect { Recipe.where(id: other.id).delete_all }.to change(described_class, :count).by(-1)
    end
  end

  describe RecipeTag do
    def build_tag(tag = "vegan", **o) = described_class.new({ recipe:, tag: }.merge(o))

    it "squishes and lowercases" do
      expect(build_tag("  High   PROTEIN ").tag).to eq("high protein")
    end

    it "rejects blank and too long tags (model and database)" do
      [ " ", "a" * 51 ].each do |value|
        expect(build_tag(value)).not_to be_valid
        expect { build_tag(value).save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation, /recipe_tags_tag_check/)
      end
    end

    it "is unique per recipe (model and index), but reusable across recipes" do
      build_tag.save!
      expect(build_tag("VEGAN")).not_to be_valid
      expect { build_tag.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
      expect(build_tag(recipe: create_recipe(author:, name: "Two"))).to be_valid
    end

    it "is removed with the recipe (destroy and cascade)" do
      build_tag.save!
      expect { recipe.destroy }.to change(described_class, :count).by(-1)
      other = create_recipe(author:, name: "Two")
      described_class.create!(recipe: other, tag: "x")
      expect { Recipe.where(id: other.id).delete_all }.to change(described_class, :count).by(-1)
    end

    it "returns tags alphabetically" do
      %w[b a].each { build_tag(_1).save! }
      expect(recipe.reload.tags.map(&:tag)).to eq(%w[a b])
    end
  end
end
