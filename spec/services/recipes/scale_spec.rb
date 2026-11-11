require "rails_helper"

RSpec.describe Recipes::Scale do
  let!(:author) { create_user }
  let!(:recipe) { create_recipe(author:) }
  # 100 g oats = 400 kcal, 50 g milk = 25 kcal, 2 eggs (55 g each) = 2 * 55 * 1.5 = 165 kcal, 2 g salt = 0 kcal
  let!(:oats) { create_product(name: "Oats", kcal_100g: 400, protein_100g: 13, fat_100g: 7, carbs_100g: 60, fiber_100g: 10) }
  let!(:milk) { create_product(name: "Milk", kcal_100g: 50, protein_100g: 3, fat_100g: 2, carbs_100g: 5) }
  let!(:egg) { create_product(name: "Egg", kcal_100g: 150, protein_100g: 12, fat_100g: 10, carbs_100g: 1, grams_per_piece: 55) }
  let!(:salt) { create_product(name: "Salt", kcal_100g: 0, protein_100g: 0, fat_100g: 0, carbs_100g: 0) }

  def line_for(result, product) = result.lines.find { _1.ingredient.product_id == product.id }

  def scale(kcal) = described_class.call(recipe: recipe.reload, target_kcal: kcal)

  context "with only exact linear ingredients" do
    before do
      add_ingredient(recipe:, product: oats, grams: 100)
      add_ingredient(recipe:, product: milk, grams: 200)
    end

    it "returns the recipe unchanged at its own energy (500 kcal)" do
      result = scale(500)
      expect(result).to be_success
      expect(result.factor).to eq(1)
      expect(result.lines.map(&:grams)).to eq([ 100, 200 ])
      expect(result.totals.kcal).to eq(500)
      expect(result.deviation_kcal).to eq(0)
    end

    it "scales everything by one factor and hits the target" do
      result = scale(1000)
      expect(result.factor).to eq(2)
      expect(line_for(result, oats)).to have_attributes(grams: 200, kcal: 800, protein: 26, fiber: 20)
      expect(line_for(result, milk).grams).to eq(400)
      expect(result.totals).to have_attributes(kcal: 1000, protein: 38)
    end

    it "does not write anything" do
      expect { scale(1000) }.not_to change { [ RecipeIngredient.count, RecipeIngredient.maximum(:updated_at) ] }
    end

    it "treats missing fiber as zero" do
      expect(line_for(scale(500), milk).fiber).to eq(0)
    end
  end

  context "with fixed and rounded ingredients" do
    before do
      add_ingredient(recipe:, product: oats, grams: 100)
      add_ingredient(recipe:, product: salt, grams: 2, scale_mode: "fixed")
      add_ingredient(recipe:, product: egg, grams: 110, rounding: "whole") # 2 eggs, 165 kcal
    end

    it "keeps fixed grams and rounds eggs to whole pieces" do
      result = scale(1000) # linear: oats 400 + eggs 165 = 565, factor = 1000/565
      expect(line_for(result, salt).grams).to eq(2)
      eggs = line_for(result, egg)
      expect(eggs.pieces).to eq(4) # 110 * 1.77 = 194.7 g = 3.54 pieces -> 4
      expect(eggs.grams).to eq(220)
    end

    it "computes energy from the rounded grams and reports the deviation" do
      result = scale(1000)
      expected = (line_for(result, oats).grams * 4) + (220 * 1.5)
      expect(result.totals.kcal).to be_within(0.1).of(expected)
      expect(result.deviation_kcal).to eq((result.totals.kcal - 1000).round(1))
    end

    it "never rounds a piece ingredient below one egg" do
      result = scale(100)
      expect(result).to be_success
      expect(line_for(result, egg).pieces).to eq(1)
      expect(result.deviation_kcal).to be > 0
    end
  end

  describe "rounding modes" do
    def grams_with(rounding, grams:, product: egg, target: 1000)
      RecipeIngredient.delete_all
      add_ingredient(recipe:, product: oats, grams: 100)
      add_ingredient(recipe:, product:, grams:, rounding:)
      line_for(scale(target), product)
    end

    it "half rounds to halves of a piece" do
      line = grams_with("half", grams: 55)
      expect(line.pieces % 0.5).to eq(0)
      expect(line.grams).to eq(line.pieces * 55)
    end

    it "step_5g rounds to multiples of 5 g and never to zero" do
      line = grams_with("step_5g", grams: 12, product: milk)
      expect(line.grams % 5).to eq(0)
      expect(line.grams).to be >= 5
    end
  end

  describe "failures" do
    it "fails without ingredients" do
      expect(scale(2000).error).to eq(:no_ingredients)
    end

    it "fails for a non-positive or non-numeric target" do
      add_ingredient(recipe:, product: oats)
      [ 0, -5, nil, "2000" ].each { |t| expect(scale(t).error).to eq(:invalid_target) }
    end

    it "fails when there is nothing linear to scale" do
      add_ingredient(recipe:, product: oats, scale_mode: "fixed")
      expect(scale(2000).error).to eq(:nothing_to_scale)
    end

    it "fails when the fixed part already reaches the target" do
      add_ingredient(recipe:, product: oats, grams: 100, scale_mode: "fixed") # 400 kcal
      add_ingredient(recipe:, product: milk, grams: 100)
      expect(scale(300).error).to eq(:target_too_low)
    end

    it "rejects infinite, NaN and absurdly large targets" do
      add_ingredient(recipe:, product: oats)
      [ Float::INFINITY, Float::NAN, 1e30, 100_001, 0.5 ].each { |t| expect(scale(t).error).to eq(:invalid_target) }
    end

    it "fails instead of raising when a piece-rounded product lost its piece weight" do
      add_ingredient(recipe:, product: oats)
      add_ingredient(recipe:, product: egg, grams: 55, rounding: "whole")
      egg.update_column(:grams_per_piece, nil)
      expect(scale(1000).error).to eq(:piece_weight_missing)
    end

    it "returns an empty, falsy-success result on failure" do
      result = scale(2000)
      expect(result).not_to be_success
      expect(result.lines).to eq([])
      expect(result.totals).to be_nil
    end
  end

  it "accepts decimal targets and returns the same exact result for Float and BigDecimal" do
    add_ingredient(recipe:, product: oats, grams: 100)
    a = scale(BigDecimal("1800.5"))
    expect(a.factor).to eq((BigDecimal("1800.5") / 400).round(4))
    expect(a.totals.kcal).to be_within(0.2).of(1800.5) # grams are rounded to 0.1 g
    expect(scale(1800.5).totals).to eq(a.totals)
  end

  it "never rounds or scales fixed lines, even with a rounding mode" do
    add_ingredient(recipe:, product: oats, grams: 100)
    add_ingredient(recipe:, product: salt, grams: 2, scale_mode: "fixed", rounding: "step_5g")
    expect(line_for(scale(1000), salt).grams).to eq(2)
  end

  it "keeps a half-piece minimum of 0.5" do
    add_ingredient(recipe:, product: oats, grams: 100)
    add_ingredient(recipe:, product: egg, grams: 20, rounding: "half")
    expect(line_for(scale(400), egg).pieces).to eq(0.5)
  end

  it "reports a large deviation instead of hiding it" do
    add_ingredient(recipe:, product: oats, grams: 10)
    add_ingredient(recipe:, product: egg, grams: 55, rounding: "whole")
    result = scale(60)
    expect(result).to be_success
    expect(result.deviation_kcal).to be > 30 # one egg alone is 82.5 kcal
  end

  it "fails with nothing_to_scale for a zero-energy linear set" do
    water = create_product(name: "Water", kcal_100g: 0, protein_100g: 0, fat_100g: 0, carbs_100g: 0)
    add_ingredient(recipe:, product: water, grams: 250)
    expect(scale(500).error).to eq(:nothing_to_scale)
  end
end
