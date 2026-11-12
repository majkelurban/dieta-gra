require "rails_helper"

RSpec.describe Recipes::KcalVariants do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 400) } }

  it "offers the recipe as stored first, then scaled versions with ingredient lines" do
    res = described_class.call(recipe:)
    expect(res).to be_success
    expect(res.variants.map(&:target_kcal)).to eq([ 300, nil, 500, 600 ].sort_by { _1 || 400 })
    base = res.variants.find(&:base?)
    expect(base.totals.kcal).to eq(400)
    expect(base.lines.map { _1.ingredient.grams }).to eq([ 400 ])
    big = res.variants.find { _1.target_kcal == 600 }
    expect(big.lines.first.grams).to eq(600)
    expect(big.percent).to eq(50)
  end

  it "leaves out variants that cannot be calculated or drift too far" do
    salt = create_product(owner: user, name: "Salt", kcal_100g: 0)
    fixed = create_recipe(author: user, name: "Fixed", meal_type: "lunch")
    add_ingredient(recipe: fixed, product: salt, grams: 5, scale_mode: "fixed")
    res = described_class.call(recipe: fixed)
    expect(res.variants.map(&:target_kcal)).to eq([ nil ])
  end

  it "drops duplicate targets (tiny recipes round to the same 10 kcal)" do
    tiny = create_recipe(author: user, name: "Tiny", meal_type: "snack").tap { add_ingredient(recipe: _1, product:, grams: 10) }
    targets = described_class.call(recipe: tiny).variants.map(&:target_kcal)
    expect(targets).to eq(targets.uniq)
  end

  it "fails for a missing recipe and one without ingredients" do
    expect(described_class.call(recipe: nil).error).to eq(:recipe_required)
    empty = create_recipe(author: user, name: "Empty", meal_type: "lunch")
    expect(described_class.call(recipe: empty).error).to eq(:no_ingredients)
  end

  it "does not write anything" do
    recipe
    expect { described_class.call(recipe:) }.not_to change { [ MealPlanEntry.count, Recipe.maximum(:updated_at) ] }
  end
end
