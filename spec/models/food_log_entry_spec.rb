require "rails_helper"

RSpec.describe FoodLogEntry do
  let!(:user) { create_user }

  def build(**o) = described_class.new({ user:, eaten_on: Date.current, meal_type: "lunch", kind: "product", name: "X", grams: 1, kcal: 1, protein: 0, fat: 0, carbs: 0 }.merge(o))

  it "is valid with defaults (fiber 0) and uses UUIDv7" do
    e = build.tap(&:save!)
    expect(e.fiber).to eq(0)
    expect(e.id).to match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/)
  end

  {
    meal_type: "brunch", kind: "manual", name: " ", grams: 0, kcal: -1, protein: -1, fat: 100_001, carbs: -1, fiber: -1
  }.each do |attr, value|
    it "rejects #{attr} = #{value.inspect} in model and database" do
      expect(build(attr => value)).not_to be_valid
      expect { build(attr => value).save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation, /food_log_entries_#{attr}_check/)
    end
  end

  it "rejects a recipe entry that carries a product link" do
    product = create_product
    expect(build(kind: "recipe", product:)).not_to be_valid
    expect { build(kind: "recipe", product:).save!(validate: false) }.to raise_error(ActiveRecord::CheckViolation, /kind_links_check/)
  end

  it "filters by day with the .for_day scope" do
    a = build.tap(&:save!)
    build(eaten_on: Date.current - 1).save!
    expect(described_class.for_day(Date.current)).to contain_exactly(a)
  end
end
