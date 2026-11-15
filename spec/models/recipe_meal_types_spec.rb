require "rails_helper"

RSpec.describe Recipe, "meal types" do
  let(:user) { create_user }

  it "backfills meal_types from meal_type and keeps both in sync" do
    r = Recipes::Create.call(user:, name: "A", meal_type: "dinner", batch_servings: 1).recipe
    expect(r.meal_types).to eq([ "dinner" ])
    r.update!(meal_types: %w[snack lunch])
    expect(r.meal_type).to eq("lunch")
  end

  it "is picked by the planner for any of its times of day" do
    rice = create_product(name: "Rice")
    r = Recipes::Create.call(user:, name: "Both", meal_types: %w[breakfast dinner], batch_servings: 1).recipe
    Recipes::AddIngredient.call(user:, recipe: r, product: rice, grams: 100)
    expect(r.all_meal_types).to contain_exactly("breakfast", "dinner")
    res = MealPlans::Generate.call(user:, from: Date.current, to: Date.current, slots: %w[dinner])
    expect(res.entries.map { _1.recipe_id }).to include(r.id)
  end
end
