require "rails_helper"

RSpec.describe Game::Quests do
  let(:user) { create_user }
  let(:date) { Date.current }

  def ids(scope) = described_class.public_send(scope, user, date).map(&:id)

  it "gives the same daily quests for everybody: meals, steps and supplements only when they apply" do
    expect(ids(:daily)).to eq(%i[meals steps])
  end

  it "asks for the full steps goal when losing weight and half of it otherwise" do
    user.user_goal.update!(goal_mode: "lose", steps_goal: 8000)
    quest = described_class.daily(user, date).find { _1.id == :steps }
    expect(quest).to have_attributes(target: 8000, label: :steps_full)
    user.user_goal.update!(goal_mode: "maintain")
    expect(described_class.daily(user, date).find { _1.id == :steps }).to have_attributes(target: 4000, label: :steps_half)
  end

  it "adds a protein quest only when building muscle" do
    user.user_goal.update!(goal_mode: "gain")
    expect(ids(:daily)).to include(:protein)
    user.user_goal.update!(goal_mode: "lose")
    expect(ids(:daily)).not_to include(:protein)
  end

  it "has no workout quest without training days and one per training day with them" do
    expect(ids(:weekly)).to eq(%i[measure])
    user.user_goal.update!(training_days: [ 1, 3, 5 ])
    expect(described_class.weekly(user, date).find { _1.id == :workouts }.target).to eq(3)
  end

  it "never makes training a daily quest" do
    user.user_goal.update!(training_days: [ 1, 2, 3, 4, 5, 6, 0 ])
    expect(ids(:daily)).not_to include(:workouts)
  end

  it "marks a quest done at its target" do
    quest = described_class::Quest.new(:meals, :daily, 3, 3, date, :meals)
    expect(quest).to be_done
    expect(quest.key).to eq("quest:daily:#{date}:meals")
  end
end

RSpec.describe Game::SyncQuests do
  let(:user) { create_user }
  let(:date) { FoodLog::Entries.today_for(user) }

  def xp = user.reload.game_profile&.xp_total.to_i

  it "pays the daily meals quest once and takes it back when an entry is removed" do
    product = create_product(owner: nil)
    entries = 3.times.map { FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "lunch").entry }
    expect(user.game_events.where(kind: "quest_daily").count).to eq(1)
    expect(xp).to eq(3 * 5 + 15)
    described_class.call(user:, date:)
    expect(xp).to eq(3 * 5 + 15)
    FoodLog::RemoveEntry.call(user:, entry: entries.first)
    expect(user.game_events.where(kind: "quest_daily")).to be_empty
    expect(xp).to eq(2 * 5)
  end

  it "pays the weekly measurement quest" do
    Measurements::Record.call(user:, weight_kg: "80")
    expect(user.game_events.where(kind: "quest_weekly").count).to eq(1)
    expect(xp).to eq(10 + 50)
  end

  it "does not pay the steps quest twice when the goal mode changes mid-day" do
    user.user_goal.update!(goal_mode: "maintain", steps_goal: 8000)
    Steps::Record.call(user:, steps: 4000)
    user.user_goal.update!(goal_mode: "lose")
    Steps::Record.call(user:, steps: 8000)
    expect(user.game_events.where("key LIKE ?", "quest:daily:%:steps").count).to eq(1)
  end

  it "takes back a quest that no longer exists (protein after leaving the gain mode)" do
    user.user_goal.update!(goal_mode: "gain", protein_goal_g: 10)
    product = create_product(owner: nil)
    FoodLog::LogProduct.call(user:, product:, grams: 500, meal_type: "lunch")
    expect(user.game_events.where("key LIKE ?", "%:protein")).to exist
    user.user_goal.update!(goal_mode: "lose")
    described_class.call(user:, date:)
    expect(user.game_events.where("key LIKE ?", "%:protein")).to be_empty
  end

  it "revokes the quest of a past day when its entry is removed" do
    product = create_product(owner: nil)
    past = date - 2
    entries = 3.times.map { FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "lunch", eaten_on: past).entry }
    described_class.call(user:, date: past)
    expect(user.game_events.where(kind: "quest_daily").count).to eq(1)
    FoodLog::RemoveEntry.call(user:, entry: entries.first)
    expect(user.game_events.where(kind: "quest_daily")).to be_empty
  end

  it "gives no quest XP for days older than 7 days back" do
    product = create_product(owner: nil)
    old = date - 8
    3.times { FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "lunch", eaten_on: old) }
    expect(user.game_events.where(kind: "quest_daily")).to be_empty
    recent = date - 6
    3.times { FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "lunch", eaten_on: recent) }
    expect(user.game_events.where(kind: "quest_daily").count).to eq(1)
  end

  it "pays nothing when the module is off" do
    Users::SetModule.call(user:, name: "gamification", enabled: false)
    Measurements::Record.call(user:, weight_kg: "80")
    expect(user.game_events).to be_empty
  end
end
