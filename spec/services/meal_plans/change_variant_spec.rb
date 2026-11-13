require "rails_helper"

RSpec.describe MealPlans::ChangeVariant do
  let!(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:entry) { create_plan_entry(user:, recipe:) }

  def call(target, e: entry, as: user) = described_class.call(user: as, entry: e, target_kcal: target)

  it "sets an offered variant and goes back to the recipe as stored with nil" do
    expect(call(BigDecimal("300"))).to be_success
    expect(entry.reload.target_kcal).to eq(300)
    expect(call(nil)).to be_success
    expect(entry.reload.target_kcal).to be_nil
  end

  it "refuses a target that is not offered and changes nothing" do
    result = call(BigDecimal("333"))
    expect(result).not_to be_success
    expect(result.entry.errors.of_kind?(:base, :invalid_target)).to be(true)
    expect(entry.reload.target_kcal).to be_nil
  end

  it "refuses junk targets without raising" do
    [ "300", Float::NAN, Float::INFINITY, 0, -5 ].each { |t| expect(call(t)).not_to be_success }
  end

  it "refuses an eaten entry" do
    MealPlans::MarkEaten.call(user:, entry:)
    result = call(BigDecimal("300"), e: entry.reload)
    expect(result.entry.errors.of_kind?(:base, :already_eaten)).to be(true)
  end

  it "refuses a product entry" do
    p_entry = MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: user_today(user), meal_type: "snack").entry
    expect(call(BigDecimal("300"), e: p_entry).entry.errors.of_kind?(:base, :not_a_recipe)).to be(true)
  end

  it "refuses somebody else's entry, no user, no entry" do
    other = create_user(email_address: "o@example.com")
    expect(call(nil, as: other).entry.errors.of_kind?(:base, :not_found)).to be(true)
    expect(call(nil, as: nil)).not_to be_success
    expect(call(nil, e: nil)).not_to be_success
    expect(entry.reload.target_kcal).to be_nil
  end

  it "refuses a recipe that cannot be calculated" do
    empty = create_plan_entry(user:, recipe: create_recipe(author: user, name: "E", meal_type: "snack"), meal_type: "snack")
    expect(call(nil, e: empty).entry.errors.of_kind?(:base, :cannot_calculate)).to be(true)
  end

  it "drops the entry's pantry reservations and rebuilds them for today" do
    Pantry::AddItem.call(user:, product:, grams: 1000)
    Pantry::Allocate.call(user:, from: entry.planned_on, to: entry.planned_on)
    expect(PantryAllocation.where(meal_plan_entry_id: entry.id).sum(:quantity)).to eq(200)
    expect(call(BigDecimal("300"))).to be_success
    expect(PantryAllocation.where(meal_plan_entry_id: entry.id).sum(:quantity)).to be_within(15).of(300)
  end
end
