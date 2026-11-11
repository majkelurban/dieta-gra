require "rails_helper"

RSpec.describe MealPlanEntry do
  let!(:user) { create_user }
  let!(:oats) { create_product(name: "Oats", kcal_100g: 400) }
  let!(:recipe) { create_recipe(author: user, name: "Porridge") }

  before { add_ingredient(recipe:, product: oats, grams: 100) }

  def build_entry(**o) = described_class.new({ user:, recipe:, planned_on: user_today(user), meal_type: "lunch" }.merge(o))

  it "is valid with defaults and reports eaten?" do
    entry = build_entry
    expect(entry).to be_valid
    expect(entry).to have_attributes(position: 0, source: "manual", target_kcal: nil)
    expect(entry).not_to be_eaten
  end

  it "validates meal type, source, position and target kcal" do
    expect(build_entry(meal_type: "brunch")).not_to be_valid
    expect(build_entry(source: "x")).not_to be_valid
    expect(build_entry(position: -1)).not_to be_valid
    expect(build_entry(target_kcal: 0)).not_to be_valid
    expect(build_entry(target_kcal: 600)).to be_valid
    expect(build_entry(planned_on: nil)).not_to be_valid
  end

  it "refuses a food log entry of another user" do
    other = create_user(email_address: "o@example.com")
    other_recipe = create_recipe(author: other, name: "X")
    add_ingredient(recipe: other_recipe, product: oats, grams: 100)
    log = FoodLog::LogRecipe.call(user: other, recipe: other_recipe).entry
    expect(build_entry(food_log_entry: log)).not_to be_valid
  end

  it "is removed with the user and with the recipe, and keeps history when a log entry goes" do
    entry = build_entry.tap(&:save!)
    log = FoodLog::LogRecipe.call(user:, recipe:).entry
    entry.update!(food_log_entry: log)
    log.destroy
    expect(entry.reload.food_log_entry_id).to be_nil
    expect { recipe.destroy }.to change(described_class, :count).by(-1)
    build_entry(recipe: create_recipe(author: user, name: "B")).save!
    expect { user.destroy }.to change(described_class, :count).by(-1)
  end

  describe "database constraints" do
    { meal_type: "brunch", source: "x", position: -1, target_kcal: 0 }.each do |attr, value|
      it "rejects #{attr} = #{value.inspect}" do
        expect { build_entry(attr => value).save!(validate: false) }
          .to raise_error(ActiveRecord::CheckViolation, /meal_plan_entries_#{attr}_check/)
      end
    end

    it "lets one food log entry belong to one plan entry only" do
      log = FoodLog::LogRecipe.call(user:, recipe:).entry
      build_entry.tap { |e| e.food_log_entry = log }.save!
      expect { build_entry.tap { |e| e.food_log_entry = log }.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
