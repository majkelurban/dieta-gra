require "rails_helper"

RSpec.describe "Pantry allocation" do
  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:egg) { create_product(name: "Egg", grams_per_piece: 60, counted_in_pieces: true) }
  let(:today) { user_today(user) }
  let!(:recipe) { create_recipe(author: user, name: "Bowl").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 200); add_ingredient(recipe: r, product: rice, grams: 100) } }
  let!(:omelette) { create_recipe(author: user, name: "Omelette").tap { |r| add_ingredient(recipe: r, product: egg, grams: 150) } }

  def stock(product, amount, **o) = Pantry::AddItem.call(user:, product:, **(product.counted_in_pieces ? { pieces: amount } : { grams: amount }), **o).item
  def entry(recipe = self.recipe, day: today, **o) = create_plan_entry(user:, recipe:, planned_on: day, **o)
  def allocate(from: today, to: today + 30) = Pantry::Allocate.call(user:, from:, to:)
  def reserved(item) = PantryAllocation.where(pantry_item: item).sum(:quantity)

  describe Pantry::Allocate do
    it "reserves what is in stock and reports nothing missing" do
      c = stock(chicken, 500)
      r = stock(rice, 500)
      e = entry
      res = allocate
      expect(res).to be_success
      expect(res.allocated).to eq(2)
      expect(res.shortages).to be_empty
      expect(reserved(c)).to eq(200)
      expect(reserved(r)).to eq(100)
      expect(e.pantry_allocations.count).to eq(2)
    end

    it "gives earlier meals the stock first and reports shortages for later ones" do
      c = stock(chicken, 300)
      stock(rice, 1000)
      first = entry(day: today, meal_type: "dinner")
      second = entry(day: today + 1)
      res = allocate
      expect(res.shortages.map { [ _1.entry, _1.product, _1.missing, _1.unit, _1.reason ] }).to eq([ [ second, chicken, 100, "g", :short ] ])
      expect(first.pantry_allocations.find_by(pantry_item: c).quantity).to eq(200)
      expect(second.pantry_allocations.find_by(pantry_item: c).quantity).to eq(100)
    end

    it "orders slots within a day by the order of the day, not alphabetically" do
      c = stock(chicken, 200)
      stock(rice, 1000)
      dinner = entry(meal_type: "dinner")
      breakfast = entry(meal_type: "breakfast", position: 1)
      allocate
      expect(breakfast.pantry_allocations.where(pantry_item: c).count).to eq(1)
      expect(dinner.pantry_allocations.where(pantry_item: c).count).to eq(0)
    end

    it "reports products that are not in the pantry at all" do
      stock(rice, 1000)
      e = entry
      res = allocate
      expect(res.shortages.map { [ _1.entry, _1.product, _1.missing, _1.reason ] }).to eq([ [ e, chicken, 200, :not_in_pantry ] ])
    end

    it "rounds pieces up to whole pieces" do
      eggs = stock(egg, 3)
      entry(omelette)
      res = allocate
      expect(reserved(eggs)).to eq(3)
      expect(res.shortages).to be_empty
      entry(omelette, day: today + 1)
      res = allocate
      expect(res.shortages.map { [ _1.missing, _1.unit ] }).to eq([ [ 3, "piece" ] ])
    end

    it "reports a missing piece weight instead of guessing" do
      eggs = stock(egg, 3)
      entry(omelette)
      # The database forbids a flagged product without piece weight, so simulate old data.
      allow_any_instance_of(Product).to receive(:grams_per_piece).and_return(nil)
      res = allocate
      expect(res.shortages.map(&:reason)).to eq([ :piece_weight_missing ])
      expect(reserved(eggs)).to eq(0)
    end

    it "does not reserve stock that expires before the meal and says so" do
      c = stock(chicken, 500, expires_on: today + 1)
      stock(rice, 500)
      ok = entry(day: today + 1)
      late = entry(day: today + 2)
      res = allocate
      expect(ok.pantry_allocations.where(pantry_item: c).count).to eq(1)
      expect(res.shortages.map { [ _1.entry, _1.reason, _1.missing ] }).to eq([ [ late, :expired, 200 ] ])
    end

    it "uses the target kcal through Recipes::Scale" do
      c = stock(chicken, 1000)
      stock(rice, 1000)
      e = entry(target_kcal: 400)
      scaled = Recipes::Scale.call(recipe:, target_kcal: 400)
      allocate
      expect(e.pantry_allocations.find_by(pantry_item: c).quantity).to eq(scaled.lines.find { _1.ingredient.product == chicken }.grams.ceil(2))
    end

    it "skips an entry that cannot be calculated and says why" do
      stock(chicken, 1000)
      empty = create_recipe(author: user, name: "Empty")
      e = entry(empty)
      res = allocate
      expect(res.skipped.map { [ _1.entry, _1.reason ] }).to eq([ [ e, :no_ingredients ] ])
      salt = create_recipe(author: user, name: "Salt only").tap { |r| add_ingredient(recipe: r, product: rice, grams: 5, scale_mode: "fixed") }
      bad = entry(salt, day: today + 1, target_kcal: 300)
      expect(allocate.skipped.map { [ _1.entry, _1.reason ] }).to include([ bad, :nothing_to_scale ])
    end

    it "recalculates the range: no double reservation, and releases what no longer fits" do
      c = stock(chicken, 500)
      stock(rice, 500)
      e = entry
      allocate
      allocate
      expect(reserved(c)).to eq(200)
      e.update!(recipe: omelette)
      allocate
      expect(reserved(c)).to eq(0)
      expect(PantryAllocation.where(meal_plan_entry: e).count).to eq(0)
    end

    it "leaves stock held by entries outside the range reserved" do
      c = stock(chicken, 300)
      stock(rice, 1000)
      outside = entry(day: today + 10)
      allocate(from: today + 10, to: today + 10)
      inside = entry(day: today)
      res = allocate(from: today, to: today + 5)
      expect(reserved(c)).to eq(300)
      expect(outside.pantry_allocations.where(pantry_item: c).sum(:quantity)).to eq(200)
      expect(inside.pantry_allocations.where(pantry_item: c).sum(:quantity)).to eq(100)
      expect(res.shortages.map(&:missing)).to eq([ 100 ])
    end

    it "ignores eaten entries and other users' entries" do
      c = stock(chicken, 500)
      stock(rice, 500)
      eaten = entry
      MealPlans::MarkEaten.call(user:, entry: eaten)
      theirs = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "Theirs"))
      allocate
      expect(PantryAllocation.count).to eq(0)
      expect(theirs.pantry_allocations.count).to eq(0)
      expect(reserved(c)).to eq(0)
    end

    it "does not touch the stock itself" do
      c = stock(chicken, 500)
      stock(rice, 500)
      entry
      allocate
      expect(c.reload.quantity).to eq(500)
      expect(c.free_quantity).to eq(300)
    end

    it "drops reservations when the meal is eaten and does not count eaten ones as held" do
      c = stock(chicken, 500)
      stock(rice, 500)
      e = entry
      allocate
      expect(c.free_quantity).to eq(300)
      MealPlans::MarkEaten.call(user:, entry: e)
      expect(PantryAllocation.where(meal_plan_entry: e).count).to eq(0)
      # an old row left behind (e.g. from before this rule) is not counted either
      PantryAllocation.insert!({ pantry_item_id: c.id, meal_plan_entry_id: e.id, quantity: 200 })
      expect(c.reload.free_quantity).to eq(300) # 500 minus the 200 g eaten
      later = entry(day: today + 1)
      expect(allocate.shortages).to be_empty
      expect(later.pantry_allocations.where(pantry_item: c).sum(:quantity)).to eq(200)
    end

    it "keeps working when a row is lowered below what is reserved, and the next run recalculates" do
      c = stock(chicken, 500)
      stock(rice, 500)
      entry
      entry(day: today + 1)
      allocate
      Pantry::SetQuantity.call(user:, item: c, grams: 250)
      expect(c.reload.free_quantity).to eq(0)
      res = allocate
      expect(reserved(c)).to eq(250)
      expect(res.shortages.map { [ _1.missing, _1.reason ] }).to eq([ [ 150, :short ] ])
    end

    it "includes meals on the expiry day and rejects the day after" do
      c = stock(chicken, 500, expires_on: today + 1)
      stock(rice, 500)
      on_day = entry(day: today + 1)
      after = entry(day: today + 2)
      res = allocate
      expect(on_day.pantry_allocations.where(pantry_item: c).count).to eq(1)
      expect(res.shortages.map { [ _1.entry, _1.reason ] }).to eq([ [ after, :expired ] ])
    end

    it "fails cleanly and saves nothing when the insert hits a conflict" do
      stock(chicken, 500)
      stock(rice, 500)
      entry
      allow(PantryAllocation).to receive(:insert_all!).and_raise(ActiveRecord::InvalidForeignKey)
      res = allocate
      expect(res.error).to eq(:conflict)
      expect(PantryAllocation.count).to eq(0)
    end

    it "validates the user and the dates" do
      expect(Pantry::Allocate.call(user: nil, from: today, to: today).error).to eq(:user_required)
      expect(allocate(from: "x").error).to eq(:invalid_date)
      expect(allocate(from: today + 2, to: today).error).to eq(:invalid_range)
      expect(allocate(from: today, to: today + 366).error).to eq(:invalid_range)
      expect(allocate(from: today, to: today + 365)).to be_success
      expect(allocate(from: today.to_s, to: (today + 1).to_s)).to be_success
    end
  end

  describe Pantry::Release do
    let!(:c) { stock(chicken, 500) }
    let!(:r) { stock(rice, 500) }
    let!(:e1) { entry }
    let!(:e2) { entry(day: today + 1) }

    before { allocate }

    it "releases one entry" do
      res = described_class.call(user:, entry: e1)
      expect(res).to be_success
      expect(res.count).to eq(2)
      expect(e2.pantry_allocations.count).to eq(2)
      expect(c.reload.quantity).to eq(500)
    end

    it "releases a range" do
      expect(described_class.call(user:, from: today, to: today + 1).count).to eq(4)
      expect(PantryAllocation.count).to eq(0)
    end

    it "does not release eaten entries or other users' entries" do
      MealPlans::MarkEaten.call(user:, entry: e1)
      expect(described_class.call(user:, entry: e1).count).to eq(0)
      expect(described_class.call(user: other, entry: e2).count).to eq(0)
      expect(PantryAllocation.where(meal_plan_entry: e2).count).to eq(2)
    end

    it "validates arguments" do
      expect(described_class.call(user: nil, entry: e1).error).to eq(:user_required)
      expect(described_class.call(user:).error).to eq(:invalid_arguments)
      expect(described_class.call(user:, entry: e1, from: today, to: today).error).to eq(:invalid_arguments)
      expect(described_class.call(user:, from: today).error).to eq(:invalid_arguments)
      expect(described_class.call(user:, from: "x", to: today).error).to eq(:invalid_date)
      expect(described_class.call(user:, from: today + 1, to: today).error).to eq(:invalid_range)
    end
  end

  describe Pantry::Expiring do
    it "lists expired and soon expiring rows with stock, ordered by date" do
      a = stock(chicken, 100, expires_on: today - 2)
      b = stock(rice, 100, expires_on: today + 3)
      c = stock(egg, 4, expires_on: today)
      far = create_product(name: "Far")
      stock(far, 100, expires_on: today + 4)
      none = create_product(name: "NoDate")
      stock(none, 100)
      empty = create_product(name: "Empty")
      Pantry::SetQuantity.call(user:, item: stock(empty, 10, expires_on: today - 1), grams: 0)
      res = described_class.call(user:)
      expect(res.expired).to eq([ a ])
      expect(res.expiring_soon).to eq([ c, b ])
      expect(described_class.call(user:, within_days: 0).expiring_soon).to eq([ c ])
    end

    it "only looks at the user's own rows and validates input" do
      Pantry::AddItem.call(user: other, product: chicken, grams: 100, expires_on: today - 1)
      expect(described_class.call(user:).expired).to be_empty
      expect(described_class.call(user: nil).error).to eq(:user_required)
      [ -1, 366, "3", 1.5, nil ].each { |d| expect(described_class.call(user:, within_days: d).error).to eq(:invalid_days) }
    end
  end
end
