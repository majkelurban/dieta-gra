require "rails_helper"

RSpec.describe MealPlans::EntryDetail do
  let!(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:entry) { create_plan_entry(user:, recipe:) }

  def call(e = entry, u = user) = described_class.call(user: u, entry: e)

  it "shows the recipe as stored when the entry has no target" do
    res = call
    expect(res).to be_success
    expect(res.totals.kcal).to eq(200)
    expect(res.lines.map(&:grams)).to eq([ 200 ])
    expect(res.target_kcal).to be_nil
  end

  it "shows the ingredients scaled to the target of the entry" do
    entry.update!(target_kcal: 300)
    res = call
    expect(res.target_kcal).to eq(300)
    expect(res.lines.first.grams).to be_within(10).of(300)
    expect(res.totals.kcal).to be_within(15).of(300)
  end

  it "gives the logged entry for an eaten meal" do
    MealPlans::MarkEaten.call(user:, entry:)
    expect(call(entry.reload).logged).to be_present
  end

  it "fails for somebody else's entry, no user, no entry" do
    other = create_user(email_address: "o@example.com")
    expect(call(entry, other).error).to eq(:not_found)
    expect(described_class.call(user: nil, entry:).error).to eq(:not_found)
    expect(described_class.call(user:, entry: nil).error).to eq(:not_found)
  end

  it "fails when the recipe cannot be calculated" do
    empty = create_plan_entry(user:, recipe: create_recipe(author: user, name: "E", meal_type: "snack"), meal_type: "snack")
    expect(call(empty).error).to eq(:cannot_calculate)
  end

  it "fails with empty lines and no totals when Scale cannot hit the target" do
    allow(Recipes::Scale).to receive(:call).and_return(Recipes::Scale::Result.new(lines: [], totals: nil, factor: nil, deviation_kcal: nil, error: :target_too_low))
    entry.update!(target_kcal: 300)
    res = call
    expect(res.error).to eq(:cannot_calculate)
    expect([ res.lines, res.totals ]).to eq([ [], nil ])
  end
end
