require "rails_helper"

RSpec.describe "Product entries in the plan" do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:eggs) { create_product(name: "Eggs", kcal_100g: 140, protein_100g: 12, fat_100g: 10, carbs_100g: 1) }
  let!(:oats) { create_product(name: "Oats", kcal_100g: 400, protein_100g: 13, fat_100g: 7, carbs_100g: 60) }
  let!(:recipe) { create_recipe(author: user, name: "Porridge", meal_type: "breakfast") }
  let(:today) { user_today(user) }
  let(:tomorrow) { today + 1 }

  before { add_ingredient(recipe:, product: oats, grams: 100) }

  def add_product(**o) = MealPlans::AddProductEntry.call(**{ user:, product: eggs, grams: 120, planned_on: tomorrow, meal_type: "breakfast" }.merge(o))

  describe "MealPlanEntry" do
    def build(**o) = MealPlanEntry.new({ user:, planned_on: today, meal_type: "lunch" }.merge(o))

    it "needs exactly one of recipe and product" do
      expect(build).not_to be_valid
      expect(build(recipe:, product: eggs, grams: 100)).not_to be_valid
      expect(build(recipe:)).to be_valid
      expect(build(product: eggs, grams: 100)).to be_valid
    end

    it "needs grams for a product, none for a recipe, and no target for a product" do
      expect(build(product: eggs)).not_to be_valid
      expect(build(product: eggs, grams: 0)).not_to be_valid
      expect(build(product: eggs, grams: 100_001)).not_to be_valid
      expect(build(product: eggs, grams: 100, target_kcal: 200)).not_to be_valid
      expect(build(recipe:, grams: 50)).not_to be_valid
    end

    it "has a name for either kind" do
      expect(build(recipe:).display_name).to eq("Porridge")
      expect(build(product: eggs, grams: 100).display_name).to eq("Eggs")
    end

    {
      "both recipe and product" => [ { recipe_id: :recipe, product_id: :eggs, grams: 100 }, /recipe_or_product_check/ ],
      "neither recipe nor product" => [ {}, /recipe_or_product_check/ ],
      "a product without grams" => [ { product_id: :eggs }, /grams_check/ ],
      "grams on a recipe" => [ { recipe_id: :recipe, grams: 5 }, /grams_check/ ],
      "zero grams" => [ { product_id: :eggs, grams: 0 }, /grams_check/ ],
      "a target on a product" => [ { product_id: :eggs, grams: 5, target_kcal: 100 }, /product_target_check/ ],
      "grams above the cap" => [ { product_id: :eggs, grams: 100_000.01 }, /grams_check/ ]
    }.each do |label, (attrs, error)|
      it "rejects #{label} in the database" do
        values = attrs.transform_values { |v| v == :recipe ? recipe.id : (v == :eggs ? eggs.id : v) }
        expect { build(**values).save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation, error)
      end
    end

    it "is removed with the product" do
      add_product
      expect { eggs.destroy }.to change(MealPlanEntry, :count).by(-1)
    end
  end

  describe "MealPlans::AddProductEntry" do
    it "plans a product on a future day at the end of the slot" do
      first = add_product
      second = add_product(product: oats, grams: 50)
      expect(first).to be_success
      expect(first.entry).to have_attributes(product_id: eggs.id, recipe_id: nil, grams: 120, planned_on: tomorrow, meal_type: "breakfast", position: 0, target_kcal: nil)
      expect(second.entry.position).to eq(1)
    end

    it "coexists with a meal in the same slot" do
      create_plan_entry(user:, recipe:, planned_on: tomorrow, meal_type: "breakfast")
      expect(add_product).to be_success
      expect(MealPlanEntry.where(planned_on: tomorrow, meal_type: "breakfast").count).to eq(2)
    end

    it "plans a past day too and reports overdue entries only for today or later" do
      create_plan_entry(user:, recipe:, planned_on: today - 2)
      expect(add_product(planned_on: today - 1).overdue).to eq([])
      # The past product entry is itself overdue now, next to the old meal.
      expect(add_product(planned_on: tomorrow).overdue.size).to eq(2)
    end

    it "re-reads the product through visibility" do
      mine = create_product(owner: other, name: "Secret")
      r = add_product(product: mine)
      expect(r).not_to be_success
      expect(r.entry.errors[:base]).to eq([ "This item is not available to you" ])
      expect(add_product(product: create_product(owner: user, name: "Mine"))).to be_success
    end

    it "accepts exactly 100000 g and refuses amounts that round to zero" do
      expect(add_product(grams: 100_000)).to be_success
      expect(add_product(grams: 0.004)).not_to be_success
      expect(add_product(grams: 0.01)).to be_success
    end

    it "refuses bad input without raising" do
      [ nil, 0, -5, Float::INFINITY, Float::NAN, "100", 100_001 ].each { |g| expect(add_product(grams: g)).not_to be_success }
      expect(add_product(user: nil)).not_to be_success
      expect(add_product(product: nil)).not_to be_success
      expect(add_product(meal_type: "brunch")).not_to be_success
      expect(add_product(planned_on: "nope")).not_to be_success
      expect(add_product(planned_on: today + 400)).not_to be_success
      expect(MealPlanEntry.count).to eq(0)
    end

    it "gives a failed Result when the product is deleted in between" do
      stale = Product.find(eggs.id)
      allow(Product).to receive(:visible_to).and_wrap_original { |m, *a| m.call(*a).tap { Product.where(id: eggs.id).delete_all } }
      r = add_product(product: stale)
      expect(r).not_to be_success
    end

    it "takes the slot lock before reading positions" do
      allow(MealPlans::Support).to receive(:lock_slot).and_call_original
      add_product
      expect(MealPlans::Support).to have_received(:lock_slot).with(user, tomorrow, "breakfast")
    end
  end

  describe "MealPlans::MarkEaten" do
    it "logs a planned product through LogProduct and links it" do
      entry = add_product(planned_on: today).entry
      r = MealPlans::MarkEaten.call(user:, entry:)
      expect(r).to be_success
      log = r.food_log_entry
      expect(log).to have_attributes(kind: "product", name: "Eggs", grams: 120, kcal: 168, eaten_on: today, meal_type: "breakfast")
      expect(entry.reload.food_log_entry_id).to eq(log.id)
    end

    it "fails with the reason when the product is no longer visible" do
      entry = add_product(planned_on: today).entry
      Product.where(id: eggs.id).update_all(owner_user_id: other.id)
      r = MealPlans::MarkEaten.call(user:, entry: entry.reload)
      expect(r).not_to be_success
      expect(r.entry.errors[:base]).to eq([ "This item is not available to you" ])
      expect(FoodLogEntry.count).to eq(0)
    end

    it "refuses a future product like a future meal" do
      entry = add_product(planned_on: tomorrow).entry
      expect(MealPlans::MarkEaten.call(user:, entry:)).not_to be_success
      expect(FoodLogEntry.count).to eq(0)
    end

    it "does not touch the pantry" do
      Pantry::AddItem.call(user:, product: eggs, grams: 500)
      entry = add_product(planned_on: today).entry
      r = MealPlans::MarkEaten.call(user:, entry:)
      expect(r.shortfalls).to eq([])
      expect(PantryItem.find_by(product_id: eggs.id).quantity).to eq(500)
    end

    it "can be undone" do
      entry = add_product(planned_on: today).entry
      MealPlans::MarkEaten.call(user:, entry:)
      expect(MealPlans::UnmarkEaten.call(user:, entry:)).to be_success
      expect(FoodLogEntry.count).to eq(0)
      expect(entry.reload.food_log_entry_id).to be_nil
    end
  end

  describe "other services" do
    it "RemoveEntry removes an uneaten product entry" do
      entry = add_product.entry
      expect(MealPlans::RemoveEntry.call(user:, entry:)).to be_success
      expect(MealPlanEntry.count).to eq(0)
    end

    it "ReplaceEntry refuses a product entry" do
      entry = add_product.entry
      r = MealPlans::ReplaceEntry.call(user:, entry:, recipe:)
      expect(r).not_to be_success
      expect(r.entry.errors[:base]).to eq([ "This is a product amount, not a meal" ])
      expect(entry.reload.product_id).to eq(eggs.id)
    end

    it "Adjust leaves product entries without a target" do
      add_product
      meal = create_plan_entry(user:, recipe:, planned_on: tomorrow)
      r = MealPlans::Adjust.call(user:, from: tomorrow, to: tomorrow, target_kcal: 500)
      expect(r.count).to eq(1)
      expect(meal.reload.target_kcal).to eq(500)
      expect(MealPlanEntry.where.not(product_id: nil).pluck(:target_kcal)).to eq([ nil ])
    end

    it "AddEntries does not treat a product as a conflict, and replace keeps products" do
      add_product(planned_on: tomorrow)
      meal = create_plan_entry(user:, recipe:, planned_on: tomorrow, meal_type: "breakfast", position: 5)
      r = MealPlans::AddEntries.call(user:, recipe:, from: tomorrow, days: 1, meal_type: "breakfast", append: false)
      expect(r.conflicts.flat_map { |_, es| es }).to eq([ meal ])
      r = MealPlans::AddEntries.call(user:, recipe:, from: tomorrow, days: 1, meal_type: "breakfast", replace: true, append: false)
      expect(r).to be_success
      expect(MealPlanEntry.where(planned_on: tomorrow, meal_type: "breakfast").pluck(:product_id).compact).to eq([ eggs.id ])
    end

    it "Generate counts only meals as taken slots" do
      add_product(planned_on: tomorrow, meal_type: "breakfast")
      r = MealPlans::Generate.call(user:, from: tomorrow, to: tomorrow, slots: %w[breakfast])
      expect(r.entries.map(&:recipe_id)).to eq([ recipe.id ])
    end

    it "Pantry needs of a product entry are empty, so Allocate and Consume ignore it" do
      Pantry::AddItem.call(user:, product: eggs, grams: 500)
      entry = add_product.entry
      expect(Pantry::Needs.for_entry(entry)).to eq([ [], nil ])
      r = Pantry::Allocate.call(user:, from: tomorrow, to: tomorrow)
      expect(r.allocated).to eq(0)
      expect(r.shortages).to eq([])
    end

    it "EntryDetail has no recipe screen for a product" do
      entry = add_product.entry
      expect(MealPlans::EntryDetail.call(user:, entry:).error).to eq(:product_entry)
    end
  end

  describe "MealPlans::DayView" do
    it "shows a product entry with the macros of its grams, in the day's planned total" do
      add_product(planned_on: tomorrow)
      meal = create_plan_entry(user:, recipe:, planned_on: tomorrow, meal_type: "breakfast")
      view = MealPlans::DayView.call(user:, date: tomorrow)
      items = view.slots["breakfast"]
      product_item = items.find { _1.entry.product? }
      expect(product_item.macros).to have_attributes(kcal: 168, protein: 14.4, fat: 12, carbs: 1.2)
      expect(view.planned.kcal).to eq(168 + 400)
      expect(items.map { _1.entry.id }).to include(meal.id)
    end

    it "shows the logged snapshot after it was eaten" do
      entry = add_product(planned_on: today).entry
      MealPlans::MarkEaten.call(user:, entry:)
      item = MealPlans::DayView.call(user:, date: today).slots["breakfast"].first
      expect(item).to be_eaten
      expect(item.macros.kcal).to eq(168)
    end

    it "does not run a query per product entry" do
      add_product(planned_on: tomorrow)
      count = ->(&blk) { n = 0; cb = ->(*, p) { n += 1 unless p[:name] == "SCHEMA" }; ActiveSupport::Notifications.subscribed(cb, "sql.active_record", &blk); n }
      one = count.call { MealPlans::DayView.call(user:, date: tomorrow) }
      4.times { |i| add_product(product: create_product(name: "P#{i}"), planned_on: tomorrow) }
      many = count.call { MealPlans::DayView.call(user:, date: tomorrow) }
      expect(many).to eq(one)
    end
  end

  describe "MealPlans::FitToGoal" do
    before { UserGoal.find_by(user_id: user.id).update!(calorie_goal: 1000) }

    it "treats a planned product as a fixed part of the day and never offers it" do
      add_product(planned_on: today)
      meal = create_plan_entry(user:, recipe:, planned_on: today, meal_type: "lunch")
      r = MealPlans::FitToGoal.call(user:, date: today, entry_ids: [ meal.id ])
      expect(r.fixed).to eq(168)
      expect(r.budget).to eq(1000 - 168)
      product_entry = MealPlanEntry.find_by(product_id: eggs.id)
      expect(MealPlans::FitToGoal.call(user:, date: today, entry_ids: [ product_entry.id ]).error).to eq(:not_found)
    end
  end
end
