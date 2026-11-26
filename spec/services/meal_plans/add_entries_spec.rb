require "rails_helper"

RSpec.describe MealPlans::AddEntries do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:chicken) { create_product(name: "Chicken") }
  let(:today) { user_today(user) }
  let!(:dinner) { create_recipe(author: user, name: "Dinner", meal_type: "dinner").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 100) } }
  let!(:soup) { create_recipe(author: user, name: "Soup", meal_type: "dinner").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 100) } }

  def call(**o) = described_class.call(user:, recipe: dinner, from: today, days: 3, **{ append: false }.merge(o))

  it "plans the recipe on consecutive days in its slot" do
    res = call
    expect(res).to be_success
    expect(res.entries.map(&:planned_on)).to eq([ today, today + 1, today + 2 ])
    expect(res.entries.map(&:meal_type).uniq).to eq([ "dinner" ])
    expect(res.entries.map(&:source).uniq).to eq([ "manual" ])
  end

  it "takes a meal type, a target and defaults to one day" do
    res = described_class.call(user:, recipe: dinner, from: today.to_s, meal_type: "lunch", target_kcal: 400)
    expect(res.entries.size).to eq(1)
    expect(res.entries.first).to have_attributes(meal_type: "lunch", target_kcal: 400)
  end

  it "asks before replacing and saves nothing without confirmation" do
    old = create_plan_entry(user:, recipe: soup, planned_on: today + 1, meal_type: "dinner")
    res = call
    expect(res).not_to be_success
    expect(res).to be_needs_confirmation
    expect(res.conflicts).to eq([ [ today + 1, [ old ] ] ])
    expect(MealPlanEntry.where(user:).pluck(:id)).to eq([ old.id ])
  end

  it "replaces not eaten entries when confirmed, with their reservations" do
    old = create_plan_entry(user:, recipe: soup, planned_on: today + 1, meal_type: "dinner")
    Pantry::AddItem.call(user:, product: chicken, grams: 1000)
    Pantry::Allocate.call(user:, from: today, to: today + 2)
    expect(PantryAllocation.where(meal_plan_entry_id: old.id)).to exist
    res = call(replace: true)
    expect(res).to be_success
    expect(res.entries.size).to eq(3)
    expect(MealPlanEntry.exists?(old.id)).to be(false)
    expect(PantryAllocation.where(meal_plan_entry_id: old.id)).not_to exist
    expect(MealPlanEntry.where(user:).count).to eq(3)
  end

  it "skips days with an eaten entry and reports them" do
    eaten = create_plan_entry(user:, recipe: soup, planned_on: today, meal_type: "dinner")
    expect(MealPlans::MarkEaten.call(user:, entry: eaten)).to be_success
    res = call
    expect(res).to be_success
    expect(res.skipped).to eq([ today ])
    expect(res.entries.map(&:planned_on)).to eq([ today + 1, today + 2 ])
    expect(eaten.reload).to be_eaten
  end

  it "leaves other slots and other users alone" do
    lunch = create_plan_entry(user:, recipe: soup, planned_on: today, meal_type: "lunch")
    theirs = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "T", meal_type: "dinner"), planned_on: today, meal_type: "dinner")
    expect(call).to be_success
    expect(MealPlanEntry.exists?(lunch.id)).to be(true)
    expect(MealPlanEntry.exists?(theirs.id)).to be(true)
  end

  it "is all or nothing when one day fails" do
    old = create_plan_entry(user:, recipe: soup, planned_on: today, meal_type: "dinner")
    calls = 0
    allow(MealPlans::AddEntry).to receive(:call).and_wrap_original do |m, **kw|
      calls += 1
      calls == 2 ? MealPlans::Result.new(entry: MealPlanEntry.new.tap { _1.errors.add(:base, "nope") }, success: false) : m.call(**kw)
    end
    res = call(replace: true)
    expect(res.error).to eq(:add_failed)
    expect(res.failed).to eq([ today + 1, [ "nope" ] ])
    expect(MealPlanEntry.where(user:).pluck(:id)).to eq([ old.id ])
  end

  it "returns the overdue entries" do
    old = create_plan_entry(user:, recipe: soup, planned_on: today - 2, meal_type: "lunch")
    expect(call.overdue).to eq([ old ])
  end

  it "takes the per-user lock shared with Generate before reading" do
    expect(MealPlans::Support).to receive(:lock_user).with(user).and_call_original
    expect(call).to be_success
  end

  it "asks about overdue entries even when the range starts in the past" do
    old = create_plan_entry(user:, recipe: soup, planned_on: today - 3, meal_type: "lunch")
    expect(call(from: today - 1).overdue).to include(old)
  end

  it "skips a whole day when one entry of the slot is eaten and another is not" do
    eaten = create_plan_entry(user:, recipe: soup, planned_on: today, meal_type: "dinner")
    MealPlans::MarkEaten.call(user:, entry: eaten)
    open = create_plan_entry(user:, recipe: soup, planned_on: today, meal_type: "dinner")
    res = call(replace: true)
    expect(res).to be_success
    expect(res.skipped).to eq([ today ])
    expect(MealPlanEntry.exists?(open.id)).to be(true)
    expect(res.removed).to be_empty
  end

  it "lists removed entries and puts new ones after existing positions" do
    old = create_plan_entry(user:, recipe: soup, planned_on: today + 1, meal_type: "dinner")
    res = call(replace: true)
    expect(res.removed).to eq([ old ])
    expect(res.entries.map(&:position).uniq).to eq([ 0 ])
  end

  it "asks again when other entries than the confirmed ones would be removed" do
    first = create_plan_entry(user:, recipe: soup, planned_on: today + 1, meal_type: "dinner")
    appeared = create_plan_entry(user:, recipe: soup, planned_on: today + 2, meal_type: "dinner")
    res = call(replace: true, confirmed_ids: [ first.id ])
    expect(res).to be_needs_confirmation
    expect(res.conflicts.map(&:first)).to eq([ today + 1, today + 2 ])
    expect(MealPlanEntry.where(user:).pluck(:id)).to match_array([ first.id, appeared.id ])
    expect(call(replace: true, confirmed_ids: [ first.id, appeared.id ])).to be_success
  end

  it "rolls back earlier removals when a removal fails" do
    a = create_plan_entry(user:, recipe: soup, planned_on: today, meal_type: "dinner")
    b = create_plan_entry(user:, recipe: soup, planned_on: today + 1, meal_type: "dinner")
    calls = 0
    allow(MealPlans::RemoveEntry).to receive(:call).and_wrap_original do |m, **kw|
      calls += 1
      calls == 2 ? MealPlans::Result.new(entry: MealPlanEntry.new.tap { _1.errors.add(:base, "nope") }, success: false) : m.call(**kw)
    end
    res = call(replace: true)
    expect(res.error).to eq(:remove_failed)
    expect(res.failed).to eq([ today + 1, [ "nope" ] ])
    expect(MealPlanEntry.where(user:).pluck(:id)).to match_array([ a.id, b.id ])
  end

  it "validates input and changes nothing" do
    expect(described_class.call(user: nil, recipe: dinner, from: today).error).to eq(:user_required)
    expect(described_class.call(user:, recipe: nil, from: today).error).to eq(:recipe_required)
    expect(call(from: "x").error).to eq(:invalid_date)
    expect(call(from: "9999-12-31").error).to eq(:invalid_date)
    expect(call(from: "1999-12-31").error).to eq(:invalid_date)
    expect(call(from: today + 365, days: 3).error).to eq(:invalid_date)
    expect(call(from: today + 364, days: 3)).to be_success
    [ 0, 15, "3", 1.5, nil ].each { |d| expect(call(days: d).error).to eq(:invalid_days) }
    expect(call(meal_type: "brunch").error).to eq(:invalid_meal_type)
    [ 0, -5, "400", Float::NAN ].each { |t| expect(call(target_kcal: t).error).to eq(:invalid_target) }
    expect(call(days: 14)).to be_success
    MealPlanEntry.delete_all
    expect(call(recipe: create_recipe(author: other, name: "Hidden", meal_type: "dinner")).error).to eq(:recipe_not_visible)
    expect(MealPlanEntry.count).to eq(0)
  end

  describe "snacks and append" do
    let!(:snack) { create_recipe(author: user, name: "Skyr", meal_type: "snack").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 100) } }

    it "adds snacks next to existing ones without conflicts, any number of times" do
      3.times { expect(described_class.call(user:, recipe: snack, from: today, days: 2)).to be_success }
      expect(MealPlanEntry.where(user:, meal_type: "snack", planned_on: today).count).to eq(3)
      expect(MealPlanEntry.where(user:, meal_type: "snack", planned_on: today).order(:position).pluck(:position)).to eq([ 0, 1, 2 ])
    end

    it "does not skip a day whose snack was eaten" do
      first = described_class.call(user:, recipe: snack, from: today).entries.first
      MealPlans::MarkEaten.call(user:, entry: first)
      res = described_class.call(user:, recipe: snack, from: today)
      expect(res).to be_success
      expect(res.skipped).to be_empty
      expect(res.entries.size).to eq(1)
    end

    it "appends to any slot with append: true and forces the replace flow with append: false" do
      call
      expect(call(append: true)).to be_success
      expect(MealPlanEntry.where(user:, meal_type: "dinner", planned_on: today).count).to eq(2)
      expect(described_class.call(user:, recipe: snack, from: today, append: false).entries.size).to eq(1)
      expect(described_class.call(user:, recipe: snack, from: today, append: false)).to be_needs_confirmation
    end
  end
end
