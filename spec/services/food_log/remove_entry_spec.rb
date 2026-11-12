require "rails_helper"

RSpec.describe FoodLog::RemoveEntry do
  let!(:user) { create_user }
  let(:product) { create_product(owner: nil, name: "Banana") }
  let!(:entry) { FoodLog::LogProduct.call(user:, product:, grams: BigDecimal("100"), meal_type: "snack").entry }

  it "deletes a free-standing entry" do
    expect(described_class.call(user:, entry:)).to be_success
    expect(FoodLogEntry.exists?(entry.id)).to be(false)
  end

  it "refuses an entry that belongs to a plan entry" do
    recipe = create_recipe(author: user, name: "R", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 100) }
    plan = create_plan_entry(user:, recipe:)
    MealPlans::MarkEaten.call(user:, entry: plan)
    res = described_class.call(user:, entry: plan.reload.food_log_entry)
    expect(res.entry.errors.of_kind?(:base, :linked_to_plan)).to be(true)
    expect(plan.reload.food_log_entry).to be_present
  end

  it "does not delete somebody else's entry or fail on nothing" do
    other = create_user(email_address: "o@example.com")
    expect(described_class.call(user: other, entry:)).not_to be_success
    expect(FoodLogEntry.exists?(entry.id)).to be(true)
    expect(described_class.call(user: nil, entry:)).not_to be_success
    expect(described_class.call(user:, entry: nil)).not_to be_success
  end

  it "is safe when the entry is already gone" do
    described_class.call(user:, entry:)
    expect(described_class.call(user:, entry:).entry.errors.of_kind?(:base, :not_found)).to be(true)
  end
end
