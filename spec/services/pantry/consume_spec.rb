require "rails_helper"

RSpec.describe Pantry::Consume do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:egg) { create_product(name: "Egg", grams_per_piece: 60, counted_in_pieces: true) }
  let!(:bowl) { create_recipe(author: user, name: "Bowl").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 200); add_ingredient(recipe: r, product: rice, grams: 100) } }
  let!(:omelette) { create_recipe(author: user, name: "Omelette").tap { |r| add_ingredient(recipe: r, product: egg, grams: 150) } }

  def stock(product, amount) = Pantry::AddItem.call(user:, product:, **(product.counted_in_pieces ? { pieces: amount } : { grams: amount })).item
  def eat(recipe, **o) = MealPlans::MarkEaten.call(user:, entry: create_plan_entry(user:, recipe:, **o))

  it "reduces the pantry when a meal is eaten" do
    c = stock(chicken, 500)
    r = stock(rice, 150)
    res = eat(bowl)
    expect(res).to be_success
    expect(res.shortfalls).to be_empty
    expect([ c.reload.quantity, r.reload.quantity ]).to eq([ 300, 50 ])
  end

  it "takes what there is, never goes below zero and reports the shortfall" do
    c = stock(chicken, 120)
    res = eat(bowl)
    expect(res).to be_success
    expect(c.reload.quantity).to eq(0)
    expect(res.shortfalls.map { [ _1.product, _1.missing, _1.unit ] }).to eq([ [ chicken, 80, "g" ] ])
  end

  it "does not report products that are not in the pantry" do
    res = eat(bowl)
    expect(res).to be_success
    expect(res.shortfalls).to be_empty
  end

  it "takes whole pieces for products counted in pieces" do
    e = stock(egg, 5)
    res = eat(omelette)
    expect(e.reload.quantity).to eq(2)
    expect(res.shortfalls).to be_empty
    res = eat(omelette, planned_on: user_today(user) - 1)
    expect(e.reload.quantity).to eq(0)
    expect(res.shortfalls.map { [ _1.missing, _1.unit ] }).to eq([ [ 1, "piece" ] ])
  end

  it "uses the target kcal like the log does" do
    c = stock(chicken, 1000)
    stock(rice, 1000)
    scaled = Recipes::Scale.call(recipe: bowl, target_kcal: 300)
    eat(bowl, target_kcal: 300)
    grams = scaled.lines.find { _1.ingredient.product == chicken }.grams.ceil(2)
    expect(c.reload.quantity).to eq(1000 - grams)
  end

  it "drops the reservations of the eaten meal and keeps those of others" do
    c = stock(chicken, 500)
    stock(rice, 500)
    e1 = create_plan_entry(user:, recipe: bowl)
    create_plan_entry(user:, recipe: bowl, planned_on: user_today(user) + 1)
    Pantry::Allocate.call(user:, from: user_today(user), to: user_today(user) + 1)
    MealPlans::MarkEaten.call(user:, entry: e1)
    expect(PantryAllocation.where(meal_plan_entry: e1).count).to eq(0)
    expect(PantryAllocation.count).to eq(2)
    expect(c.reload.quantity).to eq(300)
    expect(c.free_quantity).to eq(100)
  end

  it "leaves the pantry alone when eating is refused" do
    c = stock(chicken, 500)
    res = eat(bowl, planned_on: user_today(user) + 1)
    expect(res).not_to be_success
    expect(c.reload.quantity).to eq(500)
  end

  it "does not touch another user's pantry" do
    theirs = Pantry::AddItem.call(user: other, product: chicken, grams: 500).item
    eat(bowl)
    expect(theirs.reload.quantity).to eq(500)
  end

  it "takes nothing for a meal that cannot be calculated" do
    c = stock(chicken, 500)
    salt = create_recipe(author: user, name: "Salt only").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 5, scale_mode: "fixed") }
    entry = create_plan_entry(user:, recipe: salt, target_kcal: 300)
    expect(described_class.call(user:, entry:).shortfalls).to be_empty
    expect(c.reload.quantity).to eq(500)
  end

  it "validates input" do
    expect(described_class.call(user: nil, entry: nil).error).to eq(:user_required)
  end
end

RSpec.describe Pantry::Consume, "edge cases" do
  let!(:user) { create_user }
  let!(:egg) { create_product(name: "Egg", grams_per_piece: 60, counted_in_pieces: true) }
  let!(:chicken) { create_product(name: "Chicken") }

  it "rounds pieces once per product, not per ingredient line" do
    # Two lines of 72 g of the same product are 144 g = 3 pieces, not 2 + 2.
    recipe = create_recipe(author: user, name: "Double egg")
    Pantry::AddItem.call(user:, product: egg, pieces: 10)
    needs, = Pantry::Needs.for_entry(create_plan_entry(user:, recipe: create_recipe(author: user, name: "E").tap { |r| add_ingredient(recipe: r, product: egg, grams: 72) }))
    expect(needs.size).to eq(1)
    expect(Pantry::Needs.merge([ [ egg, 72 ], [ egg, 72 ] ])).to eq([ [ egg, 144 ] ])
    item = PantryItem.find_by(user:, product: egg)
    expect(Pantry::Needs.in_unit(item, 144)).to eq(3)
    expect(recipe).to be_persisted
  end

  it "keeps the log entry and the pantry when eating is refused, and reports an empty row" do
    c = Pantry::AddItem.call(user:, product: chicken, grams: 50).item
    Pantry::SetQuantity.call(user:, item: c, grams: 0)
    recipe = create_recipe(author: user, name: "Chicken").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 100) }
    res = MealPlans::MarkEaten.call(user:, entry: create_plan_entry(user:, recipe:))
    expect(res.shortfalls.map(&:missing)).to eq([ 100 ])
    expect(c.reload.quantity).to eq(0)
    failed = MealPlans::MarkEaten.call(user:, entry: create_plan_entry(user:, recipe:, planned_on: user_today(user) + 1))
    expect(failed).not_to be_success
    expect(failed.shortfalls).to eq([])
  end

  it "works standalone (own transaction and lock)" do
    Pantry::AddItem.call(user:, product: chicken, grams: 500)
    recipe = create_recipe(author: user, name: "C").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 100) }
    res = described_class.call(user:, entry: create_plan_entry(user:, recipe:))
    expect(res.shortfalls).to be_empty
    expect(PantryItem.first.quantity).to eq(400)
  end
end
