require "rails_helper"

RSpec.describe MealPlans::Generate do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:rice) { create_product(name: "Rice") }
  let(:today) { user_today(user) }

  def recipe(name, meal_type: "lunch", tags: [], products: [ chicken ], author: user, **o)
    create_recipe(author:, name:, meal_type:, **o).tap do |r|
      products.each { |p| add_ingredient(recipe: r, product: p, grams: 100) }
      tags.each { |t| RecipeTag.create!(recipe: r, tag: t) }
    end
  end

  def generate(**o) = described_class.call(user:, from: today, to: today + 1, slots: %w[lunch], random: Random.new(1), **o)

  it "fills empty slots with auto entries from visible recipes" do
    a = recipe("A")
    b = recipe("B")
    res = generate
    expect(res).to be_success
    expect(res.entries.map(&:source)).to eq(%w[auto auto])
    expect(res.entries.map(&:planned_on)).to eq([ today, today + 1 ])
    expect(res.entries.map(&:recipe)).to match_array([ a, b ])
    expect(res.empty_slots).to be_empty
    expect(res.allocation).to be_a(Pantry::Allocate::Result)
  end

  it "does not repeat a recipe until the pool is used up, then reuses" do
    recipe("A")
    recipe("B")
    res = described_class.call(user:, from: today, to: today + 3, slots: %w[lunch], random: Random.new(2))
    expect(res.entries.map(&:recipe_id).each_slice(2).map { _1.uniq.size }).to eq([ 2, 2 ])
  end

  it "leaves slots that already have an entry alone" do
    recipe("A")
    mine = create_plan_entry(user:, recipe: recipe("Mine"), planned_on: today)
    res = generate
    expect(res.entries.map(&:planned_on)).to eq([ today + 1 ])
    expect(mine.reload.source).to eq("manual")
  end

  it "uses only recipes visible to the user, with ingredients, of the right meal type" do
    recipe("Mine")
    recipe("Theirs private", author: other)
    recipe("Theirs public", author: other, visibility: "public")
    create_recipe(author: user, name: "Empty")
    recipe("Breakfast", meal_type: "breakfast")
    res = described_class.call(user:, from: today, to: today + 9, slots: %w[lunch], random: Random.new(1))
    expect(res.entries.map { _1.recipe.name }.to_set).to eq(Set["Mine", "Theirs public"])
  end

  it "reports slots it could not fill" do
    res = generate
    expect(res).to be_success
    expect(res.entries).to be_empty
    expect(res.allocation).to be_nil
    expect(res.empty_slots).to eq([ [ today, "lunch" ], [ today + 1, "lunch" ] ])
  end

  it "applies required and excluded tags" do
    recipe("Veg", tags: [ "vegetarian" ])
    recipe("Meat", tags: [ "meat" ])
    expect(generate(require_tags: [ "Vegetarian" ]).entries.map { _1.recipe.name }.uniq).to eq([ "Veg" ])
    MealPlanEntry.delete_all
    expect(generate(exclude_tags: [ "vegetarian" ]).entries.map { _1.recipe.name }.uniq).to eq([ "Meat" ])
  end

  it "keeps the share of tagged meals near the aim, in both directions" do
    10.times { |i| recipe("Veg #{i}", tags: [ "vegetarian" ]) }
    10.times { |i| recipe("Meat #{i}", tags: [ "meat" ]) }
    share = lambda do |ratio|
      MealPlanEntry.delete_all
      res = described_class.call(user:, from: today, to: today + 7, slots: %w[lunch], ratios: { " Vegetarian " => ratio }, random: Random.new(3))
      res.entries.count { _1.recipe.name.start_with?("Veg") }
    end
    expect(share.(0.5)).to be_between(3, 5)
    expect(share.(0)).to eq(0)
    expect(share.(1)).to eq(8)
  end

  it "falls back to other recipes when the aimed tag runs out" do
    recipe("Veg", tags: [ "vegetarian" ])
    3.times { |i| recipe("Meat #{i}", tags: [ "meat" ]) }
    res = described_class.call(user:, from: today, to: today + 1, slots: %w[lunch], ratios: { "vegetarian" => 1 }, random: Random.new(4))
    expect(res.entries.size).to eq(2)
  end

  it "ignores case and surrounding spaces in tags" do
    recipe("Veg", tags: [ "Vegetarian" ])
    recipe("Meat", tags: [ "meat" ])
    expect(generate(require_tags: [ "  vegetarian " ]).entries.map { _1.recipe.name }.uniq).to eq([ "Veg" ])
  end

  it "prefers recipes the pantry covers and stock that is about to expire" do
    covered = recipe("Covered", products: [ chicken ])
    recipe("Not covered", products: [ rice ])
    Pantry::AddItem.call(user:, product: chicken, grams: 1000)
    res = described_class.call(user:, from: today, to: today, slots: %w[lunch], random: Random.new(5))
    expect(res.entries.first.recipe).to eq(covered)
    expect(res.allocation.shortages).to be_empty
  end

  it "does not count expired stock as coverage" do
    recipe("Chicken dish", products: [ chicken ])
    rice_dish = recipe("Rice dish", products: [ rice ])
    Pantry::AddItem.call(user:, product: chicken, grams: 1000, expires_on: today - 1)
    Pantry::AddItem.call(user:, product: rice, grams: 1000)
    expect(described_class.call(user:, from: today, to: today, slots: %w[lunch]).entries.first.recipe).to eq(rice_dish)
  end

  it "stores the target kcal and fills several slots in order" do
    recipe("L"); recipe("B", meal_type: "breakfast"); recipe("D", meal_type: "dinner")
    res = described_class.call(user:, from: today, to: today, target_kcal: 500)
    expect(res.entries.map(&:meal_type)).to eq(%w[breakfast lunch dinner])
    expect(res.entries.map(&:target_kcal).uniq).to eq([ 500 ])
  end

  it "is repeatable with the same random seed" do
    6.times { |i| recipe("R#{i}") }
    names = ->(seed) { described_class.call(user:, from: today, to: today + 5, slots: %w[lunch], random: Random.new(seed)).entries.map { _1.recipe.name }.tap { MealPlanEntry.delete_all } }
    expect(names.call(7)).to eq(names.call(7))
  end

  it "does not fill a slot twice when called again" do
    recipe("A")
    expect(generate.entries.size).to eq(2)
    again = generate
    expect(again.entries).to be_empty
    expect(MealPlanEntry.where(user:).count).to eq(2)
  end

  it "takes the per-user lock before reading the taken slots" do
    recipe("A")
    expect(MealPlans::Support).to receive(:lock_user).with(user).and_call_original
    expect(generate).to be_success
  end

  it "asks about overdue entries even when the range starts in the past" do
    recipe("A")
    old = create_plan_entry(user:, recipe: recipe("Old"), planned_on: today - 3)
    expect(described_class.call(user:, from: today - 1, to: today + 1, slots: %w[lunch]).overdue).to include(old)
  end

  it "reports a failed AddEntry per slot, with the reason" do
    recipe("A")
    failing = MealPlans::Result.new(entry: MealPlanEntry.new.tap { _1.errors.add(:base, "nope") }, overdue: [], success: false)
    allow(MealPlans::AddEntry).to receive(:call).and_return(failing)
    res = generate
    expect(res).to be_success
    expect(res.entries).to be_empty
    expect(res.failed_slots.map(&:first)).to eq([ today, today + 1 ])
    expect(res.failed_slots.first.last).to eq([ "nope" ])
  end

  it "rolls everything back when the allocation fails" do
    recipe("A")
    bad = Pantry::Allocate::Result.new(allocated: [], shortages: [], skipped: [], error: :conflict)
    allow(Pantry::Allocate).to receive(:call).and_return(bad)
    res = generate
    expect(res.error).to eq(:allocation_failed)
    expect(MealPlanEntry.where(user:).count).to eq(0)
  end

  it "returns the overdue entries" do
    recipe("A")
    old = create_plan_entry(user:, recipe: recipe("Old"), planned_on: today - 2)
    expect(generate.overdue).to eq([ old ])
  end

  it "validates input and creates nothing when it fails" do
    recipe("A")
    expect(described_class.call(user: nil, from: today, to: today).error).to eq(:user_required)
    expect(generate(from: "x").error).to eq(:invalid_date)
    expect(described_class.call(user:, from: today + 1, to: today).error).to eq(:invalid_range)
    expect(described_class.call(user:, from: today, to: today + 14).error).to eq(:invalid_range)
    expect(described_class.call(user:, from: today, to: today + 13, slots: %w[lunch])).to be_success
    MealPlanEntry.delete_all
    [ [], %w[lunch lunch], %w[brunch], "lunch" ].each { |s| expect(generate(slots: s).error).to eq(:invalid_slots) }
    expect(generate(require_tags: Array.new(21) { "t#{_1}" }).error).to eq(:invalid_tags)
    expect(generate(require_tags: [ "x" * 51 ]).error).to eq(:invalid_tags)
    expect(generate(ratios: { "a" => 0.5, " A " => 0.5 }).error).to eq(:invalid_ratios)
    [ 0, -1, "5", Float::NAN ].each { |t| expect(generate(target_kcal: t).error).to eq(:invalid_target) }
    expect(generate(require_tags: [ "" ]).error).to eq(:invalid_tags)
    expect(generate(exclude_tags: "x").error).to eq(:invalid_tags)
    expect(generate(ratios: { "a" => 2 }).error).to eq(:invalid_ratios)
    expect(MealPlanEntry.count).to eq(0)
  end
end
