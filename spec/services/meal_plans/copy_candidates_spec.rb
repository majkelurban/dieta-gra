require "rails_helper"

RSpec.describe MealPlans::CopyCandidates do
  let!(:user) { create_user }
  let(:product) { create_product(owner: user, name: "Skyr", kcal_100g: 100) }
  let(:date) { Date.new(2026, 11, 13) }

  def add(day, meal, grams) = MealPlans::AddProductEntry.call(user:, product:, grams:, planned_on: day, meal_type: meal)

  it "returns days of the last 14 days only, newest first, with names and summed macros" do
    add(date - 1, "lunch", 100)
    add(date - 1, "snack", 50)
    add(date - 14, "lunch", 100)
    add(date - 15, "lunch", 100)
    add(date, "lunch", 100)
    result = described_class.call(user:, date:)
    expect(result.days.map(&:date)).to eq([ date - 1, date - 14 ])
    day = result.days.first
    expect(day.meals).to eq("lunch" => [ "Skyr" ], "snack" => [ "Skyr" ])
    expect(day.macros.kcal).to eq(150)
  end

  it "ignores other users and refuses bad input" do
    add(date - 1, "lunch", 100)
    other = create_user(email_address: "o@example.com")
    expect(described_class.call(user: other, date:).days).to be_empty
    expect(described_class.call(user: nil, date:).error).to eq(:user_required)
    expect(described_class.call(user:, date: "nope").error).to eq(:invalid_date)
  end
end
