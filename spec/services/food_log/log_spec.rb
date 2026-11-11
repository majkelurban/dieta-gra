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

    it "logs the recipe at base grams, as a snapshot for today" do
      result = call
      expect(result).to be_success
      expect(result.entry).to have_attributes(user:, recipe:, kind: "recipe", name: "Porridge", meal_type: "breakfast",
                                             eaten_on: today, grams: 100, kcal: 400, protein: 13, fiber: 10)
    end

    it "scales to the target kcal and honours meal_type" do
      entry = call(target_kcal: 600, meal_type: "snack").entry
      expect(entry).to have_attributes(grams: 150, kcal: 600, meal_type: "snack")
    end

    it "keeps the entry unchanged after the recipe is edited or deleted" do
      entry = call.entry
      RecipeIngredient.where(recipe_id: recipe.id).update_all(grams: 999)
      recipe.update!(name: "Renamed")
      Recipe.where(id: recipe.id).delete_all
      expect(entry.reload).to have_attributes(name: "Porridge", kcal: 400, recipe_id: nil)
    end

    it "accepts a past date within 30 days and refuses future and older dates" do
      expect(call(eaten_on: today - 1)).to be_success
      expect(call(eaten_on: today - 30)).to be_success
      expect(call(eaten_on: today - 31).entry.errors[:eaten_on]).to eq([ "cannot be more than 30 days in the past" ])
      expect(call(eaten_on: today + 1).entry.errors[:eaten_on]).to eq([ "cannot be in the future" ])
    end

    it "uses today in the user's time zone" do
      user.update!(time_zone: "Pacific/Auckland")
      travel_to Time.utc(2026, 11, 11, 23, 30) do # already Nov 12 in Auckland
        expect(call.entry.eaten_on).to eq(Date.new(2026, 11, 12))
      end
    end

    it "refuses an invisible recipe, nil user, nil recipe, and an uncalculable recipe" do
      theirs = create_recipe(author: other, name: "Secret")
      expect(described_class.call(user:, recipe: theirs).entry.errors[:base]).to eq([ "This item is not available to you" ])
      expect(described_class.call(user: nil, recipe:)).not_to be_success
      expect(described_class.call(user:, recipe: nil)).not_to be_success
      empty = create_recipe(author: user, name: "Empty")
      expect(described_class.call(user:, recipe: empty).entry.errors[:base]).to eq([ "This recipe cannot be calculated" ])
      expect(FoodLogEntry.count).to eq(0)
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
      expect(call.entry).to have_attributes(kind: "product", name: "Oats", grams: 50, kcal: 200, protein: 6.5, eaten_on: today)
    end

    it "refuses somebody else's private product, bad grams, bad meal type, dates out of range" do
      theirs = create_product(owner: other, name: "Theirs")
      expect(described_class.call(user:, product: theirs, grams: 10, meal_type: "snack")).not_to be_success
      [ 0, -1, nil, "5", 100_001 ].each { |g| expect(call(grams: g)).not_to be_success }
      expect(call(meal_type: "brunch")).not_to be_success
      expect(call(eaten_on: today + 1)).not_to be_success
      expect(call(eaten_on: today - 31)).not_to be_success
    end

    it "survives deleting the product and the user cascade" do
      entry = call.entry
      Product.where(id: oats.id).delete_all
      expect(entry.reload).to have_attributes(product_id: nil, name: "Oats")
      expect { User.where(id: user.id).delete_all }.to change(FoodLogEntry, :count).by(-1)
    end
  end
end
