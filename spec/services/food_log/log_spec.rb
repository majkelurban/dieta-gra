require "rails_helper"

RSpec.describe "FoodLog logging" do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let!(:oats) { create_product(name: "Oats", kcal_100g: 400, protein_100g: 13, fat_100g: 7, carbs_100g: 60, fiber_100g: 10) }
  let!(:recipe) { create_recipe(author: user, name: "Porridge", meal_type: "breakfast") }
  let(:today) { Time.use_zone(user.time_zone) { Time.zone.today } }

  before { add_ingredient(recipe:, product: oats, grams: 100) }

  describe FoodLog::LogRecipe do
    def call(**attrs) = described_class.call(user:, recipe:, **attrs)

    it "logs the recipe exactly as stored, as a snapshot for today" do
      result = call
      expect(result).to be_success
      expect(result.deviation_kcal).to be_nil
      expect(result.entry).to have_attributes(user:, recipe:, product_id: nil, kind: "recipe", name: "Porridge", meal_type: "breakfast",
                                             eaten_on: today, grams: 100, kcal: 400, protein: 13, fiber: 10)
    end

    it "logs stored grams without rounding rules, also for fixed-only recipes" do
      egg = create_product(name: "Egg", kcal_100g: 150, protein_100g: 12, fat_100g: 10, carbs_100g: 1, fiber_100g: 0, grams_per_piece: 60)
      r = create_recipe(author: user, name: "Eggs")
      add_ingredient(recipe: r, product: egg, grams: 90, scale_mode: "fixed")
      entry = described_class.call(user:, recipe: r).entry
      expect(entry).to have_attributes(grams: 90, kcal: 135)
    end

    it "scales to the target kcal, reports deviation and honours meal_type" do
      result = call(target_kcal: 600, meal_type: "snack")
      expect(result.entry).to have_attributes(grams: 150, kcal: 600, meal_type: "snack")
      expect(result.deviation_kcal).to eq(0)
    end

    it "stores what is really eaten when rounding moves the portion off target" do
      egg = create_product(name: "Egg", kcal_100g: 150, protein_100g: 12, fat_100g: 10, carbs_100g: 1, fiber_100g: 0, grams_per_piece: 60)
      r = create_recipe(author: user, name: "Omelette")
      add_ingredient(recipe: r, product: egg, grams: 120, rounding: "whole")
      result = described_class.call(user:, recipe: r, target_kcal: 200)
      expect(result).to be_success
      expect(result.entry.kcal).to eq(180)
      expect(result.deviation_kcal).to eq(-20)
    end

    it "reports bad targets and uncalculable recipes on base" do
      expect(call(target_kcal: 0).entry.errors[:base]).to eq([ "Target kcal must be a number between 1 and 100000" ])
      expect(call(target_kcal: "x").entry.errors[:base]).to be_present
      fixed_only = create_recipe(author: user, name: "Fixed")
      add_ingredient(recipe: fixed_only, product: oats, grams: 10, scale_mode: "fixed")
      expect(described_class.call(user:, recipe: fixed_only, target_kcal: 300).entry.errors[:base]).to eq([ "This recipe cannot be calculated" ])
    end

    it "keeps the entry unchanged after the recipe is edited or deleted" do
      entry = call.entry
      RecipeIngredient.where(recipe_id: recipe.id).update_all(grams: 999)
      Recipe.where(id: recipe.id).delete_all
      expect(entry.reload).to have_attributes(name: "Porridge", kcal: 400, recipe_id: nil)
    end

    it "logs stored data, not the caller's stale or modified object" do
      stale = Recipe.find(recipe.id)
      Recipe.where(id: recipe.id).update_all(name: "Fresh")
      stale.name = "Tampered"
      expect(described_class.call(user:, recipe: stale).entry.name).to eq("Fresh")
    end

    it "accepts today, 30 days back, ISO strings; refuses future, older, garbage and wrong types" do
      expect(call(eaten_on: today)).to be_success
      expect(call(eaten_on: today - 30)).to be_success
      expect(call(eaten_on: (today - 1).iso8601).entry.eaten_on).to eq(today - 1)
      expect(call(eaten_on: today - 31).entry.errors[:eaten_on]).to eq([ "cannot be more than 30 days in the past" ])
      expect(call(eaten_on: today + 1).entry.errors[:eaten_on]).to eq([ "cannot be in the future" ])
      [ "abc", "2026-02-30", 5, Time.current, DateTime.now ].each do |bad|
        expect(call(eaten_on: bad).entry.errors[:eaten_on]).to eq([ "is not a valid date" ])
      end
      expect(FoodLogEntry.where(eaten_on: [ today - 31, today + 1 ]).count).to eq(0)
    end

    it "uses today in the user's time zone, also near the 30 day boundary" do
      user.update!(time_zone: "Pacific/Auckland")
      travel_to Time.utc(2026, 11, 11, 23, 30) do # already Nov 12 in Auckland
        expect(call.entry.eaten_on).to eq(Date.new(2026, 11, 12))
        expect(call(eaten_on: Date.new(2026, 10, 13))).to be_success
        expect(call(eaten_on: Date.new(2026, 10, 12))).not_to be_success
      end
      user.update!(time_zone: "America/Los_Angeles")
      travel_to Time.utc(2026, 11, 12, 3, 0) do # still Nov 11 in LA
        expect(call.entry.eaten_on).to eq(Date.new(2026, 11, 11))
        expect(call(eaten_on: Date.new(2026, 11, 12)).entry.errors[:eaten_on]).to be_present
      end
    end

    it "refuses an invisible recipe, nil user, nil recipe and rejects an invalid meal_type" do
      theirs = create_recipe(author: other, name: "Secret")
      expect(described_class.call(user:, recipe: theirs).entry.errors[:base]).to eq([ "This item is not available to you" ])
      expect(described_class.call(user: nil, recipe:).entry.errors[:user]).to be_present
      expect(described_class.call(user:, recipe: nil).entry.errors[:recipe]).to be_present
      expect(call(meal_type: "brunch").entry.errors[:meal_type]).to be_present
      expect(FoodLogEntry.count).to eq(0)
    end

    it "refuses a recipe deleted after the caller loaded it" do
      stale = Recipe.find(recipe.id)
      Recipe.where(id: recipe.id).delete_all
      expect(described_class.call(user:, recipe: stale).entry.errors[:base]).to eq([ "This item is not available to you" ])
    end

    it "reports a vanished record when the foreign key fails at save time" do
      allow_any_instance_of(FoodLogEntry).to receive(:save).and_raise(ActiveRecord::InvalidForeignKey)
      result = call
      expect(result).not_to be_success
      expect(result.entry.errors[:base]).to eq([ "This item no longer exists" ])
    end

    it "allows logging a public recipe of somebody else" do
      creator = create_user(email_address: "c@example.com", role: "creator")
      pub = create_recipe(author: creator, name: "Public", visibility: "public")
      add_ingredient(recipe: pub, product: oats, grams: 50)
      expect(described_class.call(user:, recipe: pub)).to be_success
    end
  end

  describe FoodLog::LogProduct do
    def call(**attrs) = described_class.call(user:, product: oats, grams: 50, meal_type: "snack", **attrs)

    it "logs grams of a product as a snapshot" do
      expect(call.entry).to have_attributes(kind: "product", recipe_id: nil, name: "Oats", grams: 50, kcal: 200, protein: 6.5, eaten_on: today)
    end

    it "accepts fractional grams" do
      expect(call(grams: 12.5).entry).to have_attributes(grams: 12.5, kcal: 50)
    end

    it "refuses bad grams with an error on grams" do
      [ 0, -1, nil, "5", 100_001, 0.001, Float::INFINITY, Float::NAN, Rational(1, 3) ].each do |g|
        expect(call(grams: g).entry.errors[:grams]).to be_present, "expected #{g.inspect} to be refused"
      end
    end

    it "refuses somebody else's private product, a bad meal type and dates out of range" do
      theirs = create_product(owner: other, name: "Theirs")
      expect(described_class.call(user:, product: theirs, grams: 10, meal_type: "snack").entry.errors[:base]).to be_present
      expect(call(meal_type: "brunch").entry.errors[:meal_type]).to be_present
      expect(call(eaten_on: today + 1).entry.errors[:eaten_on]).to be_present
      expect(call(eaten_on: today - 31).entry.errors[:eaten_on]).to be_present
      expect(call(eaten_on: "junk").entry.errors[:eaten_on]).to be_present
      expect(FoodLogEntry.count).to eq(0)
    end

    it "logs stored product data, not the caller's modified object" do
      stale = Product.find(oats.id)
      stale.kcal_100g = 1
      expect(described_class.call(user:, product: stale, grams: 100, meal_type: "snack").entry.kcal).to eq(400)
    end

    it "survives deleting the product and the user cascade" do
      entry = call.entry
      Product.where(id: oats.id).delete_all
      expect(entry.reload).to have_attributes(product_id: nil, name: "Oats")
      expect { User.where(id: user.id).delete_all }.to change(FoodLogEntry, :count).by(-1)
    end
  end
end
