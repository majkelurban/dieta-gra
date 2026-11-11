require "rails_helper"

RSpec.describe RecipeIngredient do
  let!(:author) { create_user }
  let!(:recipe) { create_recipe(author:) }
  let!(:product) { create_product }

  # The product FK is deferred to commit; specs run in a transaction, so force the check.
  def settle_deferred_constraints = ActiveRecord::Base.connection.execute("SET CONSTRAINTS ALL IMMEDIATE")

  def build_line(**overrides) = described_class.new({ recipe:, product:, grams: 100 }.merge(overrides))

  it "uses UUIDv7 ids and sensible defaults" do
    line = build_line.tap(&:save!)
    expect(line.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
    expect(line).to have_attributes(scale_mode: "linear", rounding: "none", position: 0, original_text: nil)
  end

  it "requires a recipe and a product" do
    expect(described_class.new(grams: 10)).not_to be_valid
  end

  it "squishes original_text and turns blank into nil" do
    expect(build_line(original_text: "  2   eggs ").original_text).to eq("2 eggs")
    expect(build_line(original_text: " ").original_text).to be_nil
  end

  describe "validations and matching database checks" do
    {
      grams: [ 0, 100_001 ], position: [ -1, 32_768 ]
    }.each do |attr, values|
      values.each do |value|
        it "rejects #{attr} = #{value}" do
          expect(build_line(attr => value)).not_to be_valid
          expect { build_line(attr => value).save!(validate: false) }
            .to raise_error(ActiveRecord::CheckViolation, /recipe_ingredients_#{attr}_check/)
        end
      end
    end

    { scale_mode: "exact", rounding: "ceil", original_text: "a" * 1001 }.each do |attr, value|
      it "rejects #{attr} = #{value.to_s[0, 8].inspect}" do
        expect(build_line(attr => value)).not_to be_valid
        expect { build_line(attr => value).save!(validate: false) }
          .to raise_error(ActiveRecord::CheckViolation, /recipe_ingredients_#{attr}_check/)
      end
    end
  end

  describe "piece rounding" do
    it "needs a product with a piece weight" do
      %w[whole half].each do |mode|
        line = build_line(rounding: mode)
        expect(line).not_to be_valid
        expect(line.errors[:rounding]).to eq([ "needs a product with a piece weight (grams per piece)" ])
      end
    end

    it "is fine for a product with a piece weight, and step_5g never needs one" do
      egg = create_product(name: "Egg", grams_per_piece: 55)
      expect(build_line(product: egg, rounding: "whole")).to be_valid
      expect(build_line(rounding: "step_5g")).to be_valid
    end
  end

  describe "uniqueness" do
    it "allows a product once per recipe, in the model and in the database" do
      build_line.save!
      expect(build_line).not_to be_valid
      expect { build_line.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows the same product in another recipe" do
      build_line.save!
      other = create_recipe(author:, name: "Other")
      expect(build_line(recipe: other)).to be_valid
    end
  end

  describe "ordering and removal" do
    it "returns ingredients by position" do
      b = create_product(name: "B")
      add_ingredient(recipe:, product:, position: 2)
      add_ingredient(recipe:, product: b, position: 1)
      expect(recipe.reload.ingredients.map(&:product)).to eq([ b, product ])
    end

    it "is removed with the recipe (destroy and database cascade)" do
      add_ingredient(recipe:, product:)
      expect { recipe.destroy }.to change(described_class, :count).by(-1)
      other = create_recipe(author:, name: "Two")
      add_ingredient(recipe: other, product:)
      expect { Recipe.where(id: other.id).delete_all }.to change(described_class, :count).by(-1)
    end

    it "blocks deleting a product used in a recipe (database RESTRICT)" do
      add_ingredient(recipe:, product:)
      expect do
        Product.where(id: product.id).delete_all
        settle_deferred_constraints
      end.to raise_error(ActiveRecord::InvalidForeignKey)
    end

    it "still lets a user be deleted who owns both a private product and the recipe using it" do
      mine = create_product(owner: author, name: "My jam")
      add_ingredient(recipe:, product: mine)
      expect do
        User.where(id: author.id).delete_all
        settle_deferred_constraints
      end.not_to raise_error
      expect(described_class.count).to eq(0)
      expect(Product.where(id: mine.id)).to be_empty
    end
  end
end
