require "rails_helper"

RSpec.describe MealPlans::CopyDay do
  let!(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let(:day) { Date.new(2026, 11, 13) }
  let(:next_day) { day + 1 }

  def call(**kw) = described_class.call(user:, from: day, to: next_day, **kw)

  before do
    create_plan_entry(user:, recipe:, planned_on: day, meal_type: "lunch", target_kcal: 300)
    MealPlans::AddProductEntry.call(user:, product:, grams: 150, planned_on: day, meal_type: "snack")
  end

  it "copies recipes with their variant and products with their grams, as not eaten" do
    MealPlans::MarkEaten.call(user:, entry: MealPlanEntry.find_by(planned_on: day, meal_type: "lunch"))
    result = call
    expect(result).to be_success
    expect(result.entries.size).to eq(2)
    copied = MealPlanEntry.where(planned_on: next_day).index_by(&:meal_type)
    expect(copied["lunch"]).to have_attributes(recipe_id: recipe.id, target_kcal: 300, food_log_entry_id: nil)
    expect(copied["snack"]).to have_attributes(product_id: product.id, grams: 150)
  end

  it "adds next to what a taken slot already holds and limits to the asked meal types" do
    old = create_plan_entry(user:, recipe:, planned_on: next_day, meal_type: "lunch")
    result = call
    expect(result.skipped).to be_empty
    expect(result.entries.map(&:meal_type)).to match_array(%w[lunch snack])
    expect(MealPlanEntry.exists?(old.id)).to be(true)
    expect(MealPlanEntry.where(planned_on: next_day, meal_type: "lunch").count).to eq(2)
    expect(call(meal_types: [ "breakfast" ]).entries).to be_empty
  end

  it "puts the copy after what the slot already holds" do
    old = create_plan_entry(user:, recipe:, planned_on: next_day, meal_type: "lunch")
    copied = call.entries.find { _1.meal_type == "lunch" }
    ids = MealPlanEntry.where(planned_on: next_day, meal_type: "lunch").order(:position).map(&:id)
    expect(ids).to eq([ old.id, copied.id ])
  end

  it "refuses bad input without changing anything" do
    expect(described_class.call(user: nil, from: day, to: next_day).error).to eq(:user_required)
    expect(call(meal_types: [ "brunch" ]).error).to eq(:invalid_meal_type)
    expect(call(meal_types: []).error).to eq(:invalid_meal_type)
    expect(described_class.call(user:, from: day, to: day).error).to eq(:same_day)
    expect(described_class.call(user:, from: "nope", to: next_day).error).to eq(:invalid_date)
    expect(described_class.call(user:, from: day, to: "1999-01-01").error).to eq(:invalid_date)
    expect(MealPlanEntry.where(planned_on: next_day)).to be_empty
  end

  it "does not copy other users' entries" do
    other = create_user(email_address: "o@example.com")
    expect(described_class.call(user: other, from: day, to: next_day).entries).to be_empty
  end

  it "skips a recipe that stopped being visible" do
    stranger = create_user(email_address: "s@example.com")
    foreign = create_recipe(author: stranger, name: "Gone", meal_type: "dinner", visibility: "public")
    create_plan_entry(user:, recipe: foreign, planned_on: day, meal_type: "dinner")
    foreign.update!(visibility: "private")
    expect(call(meal_types: [ "dinner" ]).entries).to be_empty
  end
end
