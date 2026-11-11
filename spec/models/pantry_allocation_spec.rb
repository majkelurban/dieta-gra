require "rails_helper"

RSpec.describe PantryAllocation do
  let!(:user) { create_user }
  let!(:chicken) { create_product(name: "Chicken") }
  let!(:recipe) { create_recipe(author: user) }
  let!(:entry) { create_plan_entry(user:, recipe:) }
  let!(:item) { Pantry::AddItem.call(user:, product: chicken, grams: 500).item }

  def build(**o) = described_class.new({ pantry_item: item, meal_plan_entry: entry, quantity: 100 }.merge(o))

  it "is valid and has free stock computed from reservations" do
    build.save!
    expect(item.allocated_quantity).to eq(100)
    expect(item.free_quantity).to eq(400)
  end

  it "orders plan entries by the order of the day (SLOT_ORDER_SQL matches Recipe::MEAL_TYPES)" do
    entries = Recipe::MEAL_TYPES.reverse.map { |t| create_plan_entry(user:, recipe:, planned_on: entry.planned_on + 3, meal_type: t) }
    expect(MealPlanEntry.where(id: entries.map(&:id)).ordered.map(&:meal_type)).to eq(Recipe::MEAL_TYPES)
  end

  it "never reports negative free stock" do
    build(quantity: 300).save!
    item.update_columns(quantity: 100)
    expect(item.reload.free_quantity).to eq(0)
  end

  it "validates quantity, one reservation per pair, and the same owner" do
    expect(build(quantity: 0)).not_to be_valid
    expect(build(quantity: 1_000_001)).not_to be_valid
    build.save!
    expect(build).not_to be_valid
    other = create_user(email_address: "o@example.com")
    foreign = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "Other"))
    expect(build(meal_plan_entry: foreign).tap(&:valid?).errors[:base]).to eq([ "The pantry row and the meal belong to different users" ])
  end

  it "has database constraints and cascades" do
    expect { build(quantity: 0).save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation, /pantry_allocations_quantity_check/)
    build.save!
    expect { build.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect { entry.destroy }.to change(described_class, :count).by(-1)
    build(meal_plan_entry: create_plan_entry(user:, recipe:, planned_on: entry.planned_on + 1)).save!
    expect { item.destroy }.to change(described_class, :count).by(-1)
  end
end
