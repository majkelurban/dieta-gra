require "rails_helper"

RSpec.describe FoodLog::WeekSummary do
  let!(:user) { create_user }
  let(:monday) { Date.new(2026, 11, 9) }

  before { UserGoal.find_or_initialize_by(user_id: user.id).update!(calorie_goal: 2000, protein_goal_g: 100) }

  def eat(day, kcal)
    FoodLogEntry.new(user:, eaten_on: day, meal_type: "lunch", name: "x", grams: 100, kcal:, protein: 10, fat: 1, carbs: 1, fiber: 0, kind: "product").save!(validate: false)
  end

  it "gives 7 days Monday to Sunday for any day of that week" do
    r = described_class.call(user:, date: "2026-11-14")
    expect(r).to be_success
    expect(r.days.map(&:date)).to eq((0..6).map { monday + _1 })
    expect(r.week_start).to eq(monday)
    expect(r.average_kcal).to be_nil
    expect(r.days.map(&:status).uniq).to eq([ :empty ])
  end

  it "classifies days against the kcal goal with a 5% tolerance" do
    eat(monday, 1000)
    eat(monday + 1, 1900)
    eat(monday + 2, 2100)
    eat(monday + 3, 2101)
    eat(monday + 3, 0)
    r = described_class.call(user:, date: monday)
    expect(r.days.first(4).map(&:status)).to eq(%i[partial on_target on_target over])
    expect(r.days_on_target).to eq(2)
    expect(r.average_kcal).to eq((1000 + 1900 + 2100 + 2101) / 4.0)
  end

  it "sums several entries of a day and ignores other weeks and other users" do
    eat(monday, 1000)
    eat(monday, 1000)
    eat(monday - 1, 5000)
    eat(monday + 7, 5000)
    other = create_user(email_address: "o@example.com")
    FoodLogEntry.new(user: other, eaten_on: monday, meal_type: "lunch", name: "x", grams: 1, kcal: 9999, protein: 0, fat: 0, carbs: 0, fiber: 0, kind: "product").save!(validate: false)
    r = described_class.call(user:, date: monday)
    expect(r.days.first).to have_attributes(kcal: 2000, status: :on_target)
    expect(r.days.last.status).to eq(:empty)
  end

  it "marks days with entries as partial when there is no goal" do
    UserGoal.where(user_id: user.id).delete_all
    eat(monday, 1500)
    expect(described_class.call(user:, date: monday).days.first.status).to eq(:no_goal)
  end

  it "treats 1900 as on target, 1899 as below, and a Sunday belongs to the week before it" do
    eat(monday, 1899)
    eat(monday + 1, 1900)
    r = described_class.call(user:, date: monday + 6)
    expect(r.week_start).to eq(monday)
    expect(r.days.first(2).map(&:status)).to eq(%i[partial on_target])
  end

  it "refuses no user and bad dates" do
    expect(described_class.call(user: nil).error).to eq(:user_required)
    [ "nope", "1999-01-01", "2200-01-01", 5, DateTime.now ].each { |d| expect(described_class.call(user:, date: d).error).to eq(:invalid_date) }
  end
end
