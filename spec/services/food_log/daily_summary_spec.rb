require "rails_helper"

RSpec.describe FoodLog::DailySummary do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }
  let!(:other) { create_user(email_address: "o@example.com") }
  let(:today) { Time.use_zone(user.time_zone) { Time.zone.today } }

  def log(who: user, day: today, meal: "lunch", **n)
    FoodLogEntry.create!({ user: who, eaten_on: day, meal_type: meal, kind: "product", name: "X", grams: 100,
                           kcal: 100, protein: 10, fat: 5, carbs: 20, fiber: 2 }.merge(n))
  end

  it "returns zeros and goal-based remaining for an empty day" do
    r = described_class.call(user:)
    expect(r).to be_success
    expect(r.date).to eq(today)
    expect(r.totals).to have_attributes(kcal: 0, protein: 0, fat: 0, carbs: 0, fiber: 0)
    expect(r.entries_count).to eq(0)
    expect(r.by_meal).to eq({})
    expect(r.remaining).to have_attributes(kcal: 2000, protein: 130, fat: nil, carbs: nil)
  end

  it "sums the day, splits by meal and computes remaining and exceeded values" do
    user.user_goal.update!(calorie_goal: 300, protein_goal_g: 25, fat_goal_g: 20, carbs_goal_g: 30)
    log(meal: "breakfast", kcal: 150.5)
    log(meal: "lunch")
    log(meal: "lunch", kcal: 100.3)
    r = described_class.call(user:)
    expect(r.entries_count).to eq(3)
    expect(r.totals).to have_attributes(kcal: 350.8, protein: 30, fat: 15, carbs: 60, fiber: 6)
    expect(r.by_meal.keys).to eq(%w[breakfast lunch])
    expect(r.by_meal["lunch"].fiber).to eq(4)
    expect(r.totals.kcal).to be_a(BigDecimal)
    expect(r.entries_count).to be_an(Integer)
    expect(r.by_meal["lunch"].kcal).to eq(200.3)
    expect(r.remaining).to have_attributes(kcal: -50.8, protein: -5, fat: 5, carbs: -30)
  end

  it "ignores other days and other users" do
    log(day: today - 1)
    log(day: today + 1)
    log(who: other)
    log
    r = described_class.call(user:)
    expect([ r.entries_count, r.totals.kcal ]).to eq([ 1, 100 ])
  end

  it "accepts past dates as Date or ISO string, also older than the logging limit" do
    log(day: today - 90)
    expect(described_class.call(user:, date: today - 90).entries_count).to eq(1)
    expect(described_class.call(user:, date: (today - 90).iso8601).entries_count).to eq(1)
  end

  it "uses today in the user's time zone" do
    user.update!(time_zone: "Pacific/Auckland")
    travel_to Time.utc(2026, 11, 11, 23, 30) do
      expect(described_class.call(user:).date).to eq(Date.new(2026, 11, 12))
    end
  end

  it "keeps canonical meal order regardless of insert order" do
    %w[snack dinner breakfast lunch].each { |m| log(meal: m) }
    expect(described_class.call(user:).by_meal.keys).to eq(%w[breakfast lunch dinner snack])
  end

  it "handles only fat or carbs goals, a zero goal and future dates" do
    user.user_goal.update!(fat_goal_g: 0)
    log
    r = described_class.call(user:)
    expect(r.remaining).to have_attributes(fat: -5, carbs: nil)
    user.user_goal.update!(fat_goal_g: nil, carbs_goal_g: 50)
    expect(described_class.call(user:).remaining).to have_attributes(fat: nil, carbs: 30)
    expect(described_class.call(user:, date: today + 1)).to be_success
    expect(described_class.call(user:).goals).to eq(UserGoal.find(user.id))
  end

  it "uses today in a negative-offset zone around local midnight" do
    user.update!(time_zone: "Pacific/Honolulu")
    travel_to(Time.utc(2026, 11, 12, 9, 59)) { expect(described_class.call(user:).date).to eq(Date.new(2026, 11, 11)) } # 23:59 local
    travel_to(Time.utc(2026, 11, 12, 10, 0)) { expect(described_class.call(user:).date).to eq(Date.new(2026, 11, 12)) }
  end

  it "has no remaining without a goal record" do
    UserGoal.where(user_id: user.id).delete_all
    r = described_class.call(user: User.find(user.id))
    expect(r).to be_success
    expect([ r.goals, r.remaining ]).to eq([ nil, nil ])
  end

  it "fails for a missing user and bad dates" do
    expect(described_class.call(user: nil).error).to eq(:user_required)
    [ "abc", "2026-02-30", 5, Time.current, DateTime.now ].each do |bad|
      expect(described_class.call(user:, date: bad).error).to eq(:invalid_date)
    end
  end

  it "uses one aggregate query for entries regardless of the number of entries" do
    count = lambda do
      queries = []
      sub = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, p| queries << p[:sql] unless p[:name] == "SCHEMA" }
      described_class.call(user:)
      ActiveSupport::Notifications.unsubscribe(sub)
      queries.size
    end
    log
    one = count.call
    5.times { log }
    expect(count.call).to eq(one)
    expect(one).to eq(2) # entries aggregate + goals
  end
end
