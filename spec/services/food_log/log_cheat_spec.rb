require "rails_helper"

RSpec.describe FoodLog::LogCheat do
  let(:user) { create_user }
  let(:today) { FoodLog::Entries.today_for(user) }

  def earn_cheat
    (-14..-1).each do |i|
      %w[meals steps].each { |id| user.game_events.create!(kind: "quest_daily", key: "quest:daily:#{today + i}:#{id}", xp: 15, occurred_on: today + i) }
    end
  end

  it "refuses without a cheat meal in stock" do
    result = described_class.call(user:, meal_type: "dinner")
    expect(result).not_to be_success
    expect(result.entry.errors.of_kind?(:base, :no_cheats)).to be(true)
  end

  it "logs a cheat meal that counts as a meal for the quest and is spent from the stock" do
    earn_cheat
    result = described_class.call(user:, meal_type: "dinner")
    expect(result).to be_success
    expect(result.entry).to have_attributes(kind: "cheat", recipe_id: nil, product_id: nil, eaten_on: today)
    expect(Game::Quests.daily(user, today).find { _1.id == :meals }.progress).to eq(1)
    expect(Game::Streak.call(user:).cheats).to eq(0)
    expect(described_class.call(user:, meal_type: "lunch")).not_to be_success
  end

  it "only logs for today, so a backdated cheat cannot dodge the stock or rescue a missed day" do
    earn_cheat
    result = described_class.call(user:, meal_type: "dinner", eaten_on: today - 3)
    expect(result).not_to be_success
    expect(result.entry.errors.of_kind?(:base, :only_today)).to be(true)
    expect(user.food_log_entries).to be_empty
  end

  it "does not log twice with a stock of one" do
    earn_cheat
    2.times { described_class.call(user:, meal_type: "dinner") }
    expect(user.food_log_entries.where(kind: "cheat").count).to eq(1)
  end

  it "rejects a future date and a bad meal type" do
    earn_cheat
    expect(described_class.call(user:, meal_type: "dinner", eaten_on: today + 1)).not_to be_success
    expect(described_class.call(user:, meal_type: "brunch")).not_to be_success
  end
end
