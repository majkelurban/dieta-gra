require "rails_helper"

RSpec.describe MealPlans::ExcludeIngredient do
  let!(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice", kcal_100g: 100) }
  let(:onion) { create_product(owner: user, name: "Onion", kcal_100g: 40) }
  let(:recipe) do
    create_recipe(author: user, name: "Salad", meal_type: "lunch").tap do |r|
      add_ingredient(recipe: r, product: rice, grams: 200)
      add_ingredient(recipe: r, product: onion, grams: 50)
    end
  end
  let(:day) { Date.current + 1 }
  let!(:entry) { create_plan_entry(user:, recipe:, planned_on: day, meal_type: "lunch") }
  let(:onion_row) { recipe.ingredients.find { _1.product_id == onion.id } }
  let(:rice_row) { recipe.ingredients.find { _1.product_id == rice.id } }

  def exclude(ing, **kw) = described_class.call(user:, entry:, ingredient_id: ing.id, **kw)

  it "leaves the ingredient out of this entry only, and lowers the day total" do
    expect(MealPlans::DayView.call(user:, date: day).planned.kcal).to eq(220)
    expect(exclude(onion_row)).to be_success
    expect(MealPlans::DayView.call(user:, date: day).planned.kcal).to eq(200)
    expect(recipe.reload.ingredients.count).to eq(2)
    expect(entry.reload.excluded_ingredient_ids).to eq([ onion_row.id ])
  end

  it "is idempotent and can be restored" do
    2.times { expect(exclude(onion_row)).to be_success }
    expect(entry.exclusions.count).to eq(1)
    expect(exclude(onion_row, restore: true)).to be_success
    expect(exclude(onion_row, restore: true)).to be_success
    expect(entry.exclusions.count).to eq(0)
  end

  it "returns the entry to the base variant, so the meal gets smaller" do
    entry.update!(target_kcal: 110)
    expect(exclude(onion_row)).to be_success
    expect(entry.reload.target_kcal).to be_nil
  end

  it "is carried over by CopyDay and cleared by ReplaceEntry" do
    exclude(onion_row)
    copy = MealPlans::CopyDay.call(user:, from: day, to: day + 1).entries.first
    expect(copy.excluded_ingredient_ids).to eq([ onion_row.id ])
  end

  it "refuses the last ingredient, a foreign ingredient, an eaten entry and a product entry" do
    exclude(onion_row)
    result = exclude(rice_row)
    expect(result).not_to be_success
    expect(result.entry.errors.of_kind?(:base, :last_ingredient)).to be(true)
    other = create_recipe(author: user, name: "Other", meal_type: "lunch").tap { add_ingredient(recipe: _1, product: rice, grams: 10) }
    expect(described_class.call(user:, entry:, ingredient_id: other.ingredients.first.id)).not_to be_success
    expect(described_class.call(user:, entry:, ingredient_id: "junk")).not_to be_success
    expect(described_class.call(user: nil, entry:, ingredient_id: onion_row.id)).not_to be_success
    product_entry = MealPlans::AddProductEntry.call(user:, product: rice, grams: 50, planned_on: day, meal_type: "snack").entry
    expect(described_class.call(user:, entry: product_entry, ingredient_id: onion_row.id)).not_to be_success
  end

  it "logs the meal without the ingredient when it is eaten" do
    exclude(onion_row)
    entry.update_columns(planned_on: Date.current)
    result = MealPlans::MarkEaten.call(user:, entry: entry.reload)
    expect(result).to be_success
    expect(result.food_log_entry.kcal).to eq(200)
    expect(exclude(onion_row, restore: true)).not_to be_success
  end

  it "does not touch another user's entry" do
    other = create_user(email_address: "o@example.com")
    expect(described_class.call(user: other, entry:, ingredient_id: onion_row.id)).not_to be_success
    expect(entry.exclusions.count).to eq(0)
  end
end
