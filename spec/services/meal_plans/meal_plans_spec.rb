require "rails_helper"

RSpec.describe "MealPlans" do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:oats) { create_product(name: "Oats", kcal_100g: 400, protein_100g: 13, fat_100g: 7, carbs_100g: 60, fiber_100g: 10) }
  let!(:recipe) { create_recipe(author: user, name: "Porridge", meal_type: "breakfast") }
  let!(:other_recipe) { create_recipe(author: user, name: "Rice", meal_type: "lunch") }
  let(:today) { user_today(user) }

  before do
    add_ingredient(recipe:, product: oats, grams: 100)
    add_ingredient(recipe: other_recipe, product: oats, grams: 50)
  end

  describe "a row deleted by a parallel request" do
    it "gives a failed Result instead of an exception in Replace, Remove and MarkEaten" do
      entry = create_plan_entry(user:, recipe:)
      stale = MealPlanEntry.find(entry.id)
      MealPlanEntry.where(id: entry.id).delete_all
      expect(MealPlans::RemoveEntry.call(user:, entry: stale)).not_to be_success
      expect(MealPlans::ReplaceEntry.call(user:, entry: stale, recipe: other_recipe)).not_to be_success
      r = MealPlans::MarkEaten.call(user:, entry: stale)
      expect(r.entry.errors[:base]).to eq([ "This plan entry does not exist" ])
      expect(FoodLogEntry.count).to eq(0)
    end

    it "rolls the food log entry back when the link cannot be saved" do
      entry = create_plan_entry(user:, recipe:)
      allow_any_instance_of(MealPlanEntry).to receive(:update).and_return(false)
      expect(MealPlans::MarkEaten.call(user:, entry:)).not_to be_success
      expect(FoodLogEntry.count).to eq(0)
    end

    it "marks a stale instance only once" do
      entry = create_plan_entry(user:, recipe:)
      stale = MealPlanEntry.find(entry.id)
      expect(MealPlans::MarkEaten.call(user:, entry:)).to be_success
      expect(MealPlans::MarkEaten.call(user:, entry: stale)).not_to be_success
      expect(FoodLogEntry.count).to eq(1)
    end
  end

  describe "foreign keys" do
    it "frees the plan entry when its log entry is deleted, and drops entries with the recipe or the user" do
      entry = create_plan_entry(user:, recipe:)
      log = MealPlans::MarkEaten.call(user:, entry:).food_log_entry
      log.destroy
      expect(entry.reload).not_to be_eaten
      expect { recipe.destroy }.to change(MealPlanEntry, :count).by(-1)
      create_plan_entry(user:, recipe: other_recipe)
      expect { user.destroy }.to change(MealPlanEntry, :count).by(-1)
    end
  end

  describe "date boundaries at a fixed time" do
    it "uses the user's local day for the future check (Pacific/Tongatapu is a day ahead of UTC)" do
      user.update!(time_zone: "Pacific/Tongatapu")
      travel_to(Time.utc(2026, 11, 11, 12, 0)) do # 01:00 on the 12th locally
        expect(MealPlans::AddEntry.call(user:, recipe:, planned_on: Date.new(2026, 10, 13))).to be_success
        r = MealPlans::AddEntry.call(user:, recipe:, planned_on: Date.new(2026, 10, 12))
        expect(r).to be_success
        # local today is the 12th, so the 12th is not the future for MarkEaten and the 13th is
        expect(MealPlans::MarkEaten.call(user:, entry: r.entry)).to be_success
        future = MealPlans::AddEntry.call(user:, recipe:, planned_on: Date.new(2026, 11, 13)).entry
        expect(MealPlans::MarkEaten.call(user:, entry: future)).not_to be_success
      end
    end
  end

  describe MealPlans::AddEntry do
    def call(**a) = described_class.call(user:, recipe:, planned_on: today, **a)

    it "plans a recipe in its own slot and appends to the end of the slot" do
      first = call
      second = call
      expect(first).to be_success
      expect(first.entry).to have_attributes(user:, recipe:, planned_on: today, meal_type: "breakfast", position: 0, source: "manual")
      expect(second.entry.position).to eq(1)
      expect(call(meal_type: "snack").entry.position).to eq(0)
    end

    it "accepts ISO strings, a target and a source" do
      r = call(planned_on: (today + 3).iso8601, target_kcal: 500, source: "creator_plan")
      expect(r.entry).to have_attributes(planned_on: today + 3, target_kcal: 500, source: "creator_plan")
    end

    it "allows any day, far past or far future" do
      expect(call(planned_on: today + 400)).to be_success
      expect(call(planned_on: today - 400)).to be_success
    end

    it "rejects bad dates, Time and DateTime" do
      [ nil, "nope", Time.current, DateTime.now, 5 ].each do |bad|
        r = call(planned_on: bad)
        expect(r).not_to be_success
        expect(r.entry.errors[:planned_on]).to eq([ "is not a valid date" ])
      end
    end

    it "needs a user and a recipe" do
      expect(described_class.call(user: nil, recipe:, planned_on: today)).not_to be_success
      expect(described_class.call(user:, recipe: nil, planned_on: today)).not_to be_success
    end

    it "refuses recipes the user cannot see" do
      mine = create_recipe(author: other, name: "Private")
      r = described_class.call(user:, recipe: mine, planned_on: today)
      expect(r).not_to be_success
      expect(r.entry.errors[:base]).to eq([ "This item is not available to you" ])
    end

    it "plans public recipes of others" do
      creator = create_user(role: "creator", email_address: "c@example.com")
      pub = Recipes::Create.call(user: creator, **recipe_attributes(name: "Pub", visibility: "public")).recipe
      expect(described_class.call(user:, recipe: pub, planned_on: today)).to be_success
    end

    it "handles a recipe deleted meanwhile" do
      ghost = Recipe.new(id: SecureRandom.uuid)
      expect(described_class.call(user:, recipe: ghost, planned_on: today)).not_to be_success
    end

    it "keeps the order inside a slot by position, then id" do
      3.times { call }
      expect(MealPlanEntry.for_day(today).ordered.map(&:position)).to eq([ 0, 1, 2 ])
    end

    it "rejects non-string meal types before touching the database" do
      [ { "a" => 1 }, [ "lunch" ], 5 ].each { |bad| expect(call(meal_type: bad)).not_to be_success }
    end

    it "rejects a bad meal type and bad target" do
      expect(call(meal_type: "brunch")).not_to be_success
      expect(call(target_kcal: 0)).not_to be_success
      expect(MealPlanEntry.count).to eq(0)
    end
  end

  describe MealPlans::ReplaceEntry do
    let!(:entry) { create_plan_entry(user:, recipe:, meal_type: "breakfast", target_kcal: 500) }

    it "swaps the recipe and keeps the rest" do
      r = described_class.call(user:, entry:, recipe: other_recipe)
      expect(r).to be_success
      expect(entry.reload).to have_attributes(recipe: other_recipe, meal_type: "breakfast", target_kcal: 500, position: 0)
    end

    it "keeps slot and target when the new recipe has another meal type" do
      dinner = create_recipe(author: user, name: "Soup", meal_type: "dinner")
      add_ingredient(recipe: dinner, product: oats, grams: 100)
      described_class.call(user:, entry:, recipe: dinner)
      expect(entry.reload).to have_attributes(recipe: dinner, meal_type: "breakfast", target_kcal: 500)
    end

    it "refuses someone else's entry, invisible recipes, eaten entries and missing input" do
      expect(described_class.call(user: other, entry:, recipe: other_recipe)).not_to be_success
      expect(described_class.call(user:, entry:, recipe: create_recipe(author: other, name: "Z"))).not_to be_success
      expect(described_class.call(user:, entry:, recipe: nil)).not_to be_success
      expect(described_class.call(user: nil, entry:, recipe: other_recipe)).not_to be_success
      expect(described_class.call(user:, entry: nil, recipe: other_recipe)).not_to be_success
      MealPlans::MarkEaten.call(user:, entry:)
      r = described_class.call(user:, entry:, recipe: other_recipe)
      expect(r.entry.errors[:base]).to eq([ "This meal is already marked as eaten" ])
      expect(entry.reload.recipe).to eq(recipe)
    end
  end

  describe MealPlans::RemoveEntry do
    let!(:entry) { create_plan_entry(user:, recipe:) }

    it "removes an uneaten entry owned by the user" do
      expect(described_class.call(user: other, entry:)).not_to be_success
      expect { described_class.call(user:, entry:) }.to change(MealPlanEntry, :count).by(-1)
    end

    it "keeps eaten entries" do
      MealPlans::MarkEaten.call(user:, entry:)
      r = described_class.call(user:, entry:)
      expect(r).not_to be_success
      expect(MealPlanEntry.count).to eq(1)
    end

    it "reports an already removed entry" do
      entry.destroy
      expect(described_class.call(user:, entry:)).not_to be_success
    end
  end

  describe MealPlans::MarkEaten do
    it "logs one portion on the planned day with the entry's slot and links it" do
      entry = create_plan_entry(user:, recipe:, planned_on: today - 2, meal_type: "snack")
      r = described_class.call(user:, entry:)
      expect(r).to be_success
      expect(r.food_log_entry).to have_attributes(user:, recipe:, eaten_on: today - 2, meal_type: "snack", kcal: 400)
      expect(entry.reload.food_log_entry).to eq(r.food_log_entry)
      expect(entry).to be_eaten
    end

    it "uses the target kcal" do
      entry = create_plan_entry(user:, recipe:, target_kcal: 600)
      expect(described_class.call(user:, entry:).food_log_entry).to have_attributes(kcal: 600, grams: 150)
    end

    it "cannot log the same entry twice" do
      entry = create_plan_entry(user:, recipe:)
      described_class.call(user:, entry:)
      r = described_class.call(user:, entry:)
      expect(r.entry.errors[:base]).to eq([ "This meal is already marked as eaten" ])
      expect(FoodLogEntry.count).to eq(1)
    end

    it "refuses future days and logs nothing" do
      future = create_plan_entry(user:, recipe:, planned_on: today + 1)
      r = described_class.call(user:, entry: future)
      expect(r).not_to be_success
      expect(r.entry.errors[:base]).to eq([ "Eaten on cannot be in the future" ])
      expect(FoodLogEntry.count).to eq(0)
    end

    it "lets a forgotten meal from long ago be marked on its own day" do
      old = create_plan_entry(user:, recipe:, planned_on: today - 90)
      expect(described_class.call(user:, entry: old).food_log_entry.eaten_on).to eq(today - 90)
    end

    it "refuses unknown and foreign entries" do
      entry = create_plan_entry(user:, recipe:)
      expect(described_class.call(user: other, entry:)).not_to be_success
      expect(described_class.call(user: nil, entry:)).not_to be_success
      expect(described_class.call(user:, entry: nil)).not_to be_success
    end

    it "marks the meal as eaten also when the recipe turned private to someone else" do
      creator = create_user(role: "creator", email_address: "c@example.com")
      pub = Recipes::Create.call(user: creator, **recipe_attributes(name: "Pub", visibility: "public")).recipe
      add_ingredient(recipe: pub, product: oats, grams: 100)
      entry = create_plan_entry(user:, recipe: pub)
      pub.update!(visibility: "private")
      r = described_class.call(user:, entry:)
      expect(r).not_to be_success
      expect(entry.reload).not_to be_eaten
    end
  end

  describe MealPlans::Adjust do
    def call(**a) = described_class.call(user:, from: today, to: today + 6, target_kcal: 550, **a)

    it "sets the target on uneaten entries in the range only" do
      inside = create_plan_entry(user:, recipe:, planned_on: today + 1)
      edge = create_plan_entry(user:, recipe:, planned_on: today + 6)
      outside = create_plan_entry(user:, recipe:, planned_on: today + 7)
      eaten = create_plan_entry(user:, recipe:, planned_on: today)
      MealPlans::MarkEaten.call(user:, entry: eaten)
      foreign = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "Z"))
      r = call
      expect(r).to be_success
      expect(r.count).to eq(2)
      expect([ inside, edge ].map { |e| e.reload.target_kcal }).to all(eq(550))
      expect([ outside, eaten, foreign ].map { |e| e.reload.target_kcal }).to all(be_nil)
    end

    it "can be limited to one meal type" do
      a = create_plan_entry(user:, recipe:, meal_type: "lunch")
      b = create_plan_entry(user:, recipe:, meal_type: "dinner")
      expect(call(meal_type: "dinner").count).to eq(1)
      expect(a.reload.target_kcal).to be_nil
      expect(b.reload.target_kcal).to eq(550)
      expect(call(meal_type: "brunch")).not_to be_success
    end

    it "accepts floats and decimals and rounds to one place" do
      e = create_plan_entry(user:, recipe:)
      call(target_kcal: 550.26)
      expect(e.reload.target_kcal).to eq(550.3)
      call(target_kcal: BigDecimal("600"))
      expect(e.reload.target_kcal).to eq(600)
    end

    it "rejects bad targets, dates and ranges" do
      [ 0, 0.04, -5, 100_001, "550", nil, Float::NAN, Float::INFINITY ].each do |bad|
        expect(call(target_kcal: bad)).not_to be_success
      end
      expect(call(from: "x")).not_to be_success
      expect(call(from: today + 1, to: today)).not_to be_success
      expect(call(from: today, to: today + 366)).not_to be_success
      expect(call(from: today, to: today + 365)).to be_success
      expect(described_class.call(user: nil, from: today, to: today, target_kcal: 500)).not_to be_success
    end
  end
end

RSpec.describe "Meal plans and the pantry" do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:recipe) { create_recipe(author: user, name: "Chicken").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 200) } }
  let!(:other_recipe) { create_recipe(author: user, name: "Other", meal_type: "lunch").tap { |r| add_ingredient(recipe: r, product: chicken, grams: 100) } }
  let(:today) { user_today(user) }

  def reserved_for(entry) = PantryAllocation.where(meal_plan_entry: entry).count

  before { Pantry::AddItem.call(user:, product: chicken, grams: 1000) }

  def planned(**o) = create_plan_entry(user:, recipe:, **o)

  def allocate = Pantry::Allocate.call(user:, from: today - 5, to: today + 5)

  it "drops the reservations of a replaced entry" do
    e = planned
    allocate
    expect(reserved_for(e)).to eq(1)
    MealPlans::ReplaceEntry.call(user:, entry: e, recipe: other_recipe)
    expect(reserved_for(e)).to eq(0)
  end

  it "keeps the reservations when replacing fails" do
    e = planned
    allocate
    MealPlans::ReplaceEntry.call(user:, entry: e, recipe: Recipe.new(id: SecureRandom.uuid))
    expect(reserved_for(e)).to eq(1)
  end

  it "removes the reservations with a removed entry" do
    e = planned
    allocate
    MealPlans::RemoveEntry.call(user:, entry: e)
    expect(PantryAllocation.count).to eq(0)
  end

  it "drops the reservations of adjusted entries only" do
    inside = planned
    outside = planned(planned_on: today + 3)
    next_day_dinner = planned(planned_on: today + 1, meal_type: "dinner")
    allocate
    res = MealPlans::Adjust.call(user:, from: today, to: today + 1, target_kcal: 300)
    expect(res.count).to eq(2)
    expect(reserved_for(inside)).to eq(0)
    expect(reserved_for(next_day_dinner)).to eq(0)
    expect(reserved_for(outside)).to eq(1)
    expect(inside.reload.target_kcal).to eq(300)
  end

  it "keeps reservations when replacing with the same recipe, and refuses eaten entries" do
    e = planned
    allocate
    MealPlans::ReplaceEntry.call(user:, entry: e, recipe:)
    expect(reserved_for(e)).to eq(1)
    MealPlans::MarkEaten.call(user:, entry: e)
    expect(MealPlans::ReplaceEntry.call(user:, entry: e, recipe: other_recipe)).not_to be_success
    expect(MealPlans::RemoveEntry.call(user:, entry: e)).not_to be_success
  end

  it "adjusts only the given meal type and only the user's own entries" do
    lunch = planned
    dinner = planned(meal_type: "dinner")
    other = create_user(email_address: "o@example.com")
    theirs = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "Theirs"))
    Pantry::AddItem.call(user: other, product: chicken, grams: 1000)
    Pantry::Allocate.call(user: other, from: today, to: today)
    allocate
    expect(MealPlans::Adjust.call(user:, from: today, to: today, target_kcal: 300, meal_type: "lunch").count).to eq(1)
    expect(reserved_for(lunch)).to eq(0)
    expect(reserved_for(dinner)).to eq(1)
    expect(theirs.reload.target_kcal).to be_nil
  end

  it "uses the user's time zone for what is overdue" do
    user.update!(time_zone: "Pacific/Auckland")
    travel_to Time.utc(2026, 11, 11, 23, 30) do
      local_today = Time.use_zone("Pacific/Auckland") { Time.zone.today }
      yesterday = planned(planned_on: local_today - 1)
      planned(planned_on: local_today)
      res = MealPlans::AddEntry.call(user:, recipe:, planned_on: local_today + 1)
      expect(res.overdue).to eq([ yesterday ])
    end
  end

  it "leaves the reservations alone when adjusting is refused" do
    e = planned
    allocate
    expect(MealPlans::Adjust.call(user:, from: today, to: today, target_kcal: 0)).not_to be_success
    expect(reserved_for(e)).to eq(1)
  end

  describe "overdue entries when planning" do
    it "returns earlier unmarked entries when the new meal is for today or later, in order" do
      old = planned(planned_on: today - 3)
      older = planned(planned_on: today - 5, meal_type: "dinner")
      eaten = planned(planned_on: today - 2)
      MealPlans::MarkEaten.call(user:, entry: eaten)
      res = MealPlans::AddEntry.call(user:, recipe:, planned_on: today + 2)
      expect(res).to be_success
      expect(res.overdue).to eq([ older, old ])
      expect(MealPlans::AddEntry.call(user:, recipe:, planned_on: today).overdue).to eq([ older, old ])
    end

    it "returns nothing when planning in the past, when nothing is overdue, or on failure" do
      planned(planned_on: today - 3)
      expect(MealPlans::AddEntry.call(user:, recipe:, planned_on: today - 1).overdue).to eq([])
      expect(MealPlans::AddEntry.call(user:, recipe: nil, planned_on: today + 1).overdue).to eq([])
      MealPlanEntry.delete_all
      expect(MealPlans::AddEntry.call(user:, recipe:, planned_on: today + 1).overdue).to eq([])
    end

    it "does not return other users' entries, and changes nothing itself" do
      other = create_user(email_address: "o@example.com")
      create_plan_entry(user: other, recipe: create_recipe(author: other, name: "Theirs"), planned_on: today - 3)
      mine = planned(planned_on: today - 3)
      allocate
      res = MealPlans::AddEntry.call(user:, recipe:, planned_on: today + 1)
      expect(res.overdue).to eq([ mine ])
      expect(reserved_for(mine)).to eq(1)
    end

    it "caps the list" do
      60.times { |i| planned(planned_on: today - 1 - i / Recipe::MEAL_TYPES.size, meal_type: Recipe::MEAL_TYPES[i % Recipe::MEAL_TYPES.size], position: i) }
      expect(MealPlans::AddEntry.call(user:, recipe:, planned_on: today).overdue.size).to eq(50)
    end
  end
end
