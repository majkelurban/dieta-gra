require "rails_helper"

RSpec.describe Game::Streak do
  let(:user) { create_user }
  let(:today) { FoodLog::Entries.today_for(user) }

  # A new user has two daily quests (meals, steps), so a day counts with both done.
  def finish_day(offset, ids = %w[meals steps])
    day = today + offset
    ids.each { user.game_events.create!(kind: "quest_daily", key: "quest:daily:#{day}:#{_1}", xp: 15, occurred_on: day) }
  end

  def streak = described_class.call(user:, today:)

  it "is zero without any finished day" do
    expect(streak).to have_attributes(current: 0, best: 0, freezes: 0, today_done: false)
  end

  it "counts consecutive finished days and adds today once it is done" do
    [ -3, -2, -1 ].each { finish_day(_1) }
    expect(streak).to have_attributes(current: 3, best: 3, today_done: false)
    finish_day(0)
    expect(streak).to have_attributes(current: 4, today_done: true)
  end

  it "does not count a day without the meals quest" do
    finish_day(-1, %w[steps protein])
    expect(streak.current).to eq(0)
  end

  it "starts again after a missed day, keeping the best streak" do
    [ -6, -5, -4 ].each { finish_day(_1) }
    [ -2, -1 ].each { finish_day(_1) }
    expect(streak).to have_attributes(current: 2, best: 3)
  end

  it "earns a freeze after 7 days" do
    (-7..-1).each { finish_day(_1) }
    expect(streak).to have_attributes(current: 7, freezes: 1)
  end

  it "spends a freeze on one missed day and keeps the streak" do
    (-9..-3).each { finish_day(_1) }
    finish_day(-1)
    expect(streak).to have_attributes(current: 8, freezes: 0)
  end

  it "breaks the streak after a second missed day in a row with no freeze left" do
    (-9..-3).each { finish_day(_1) }
    expect(streak).to have_attributes(current: 0, best: 7, freezes: 0)
  end

  it "does not rewrite past days when a third daily quest appears later" do
    user.user_goal.update!(goal_mode: "gain", protein_goal_g: 130)
    (-3..-1).each { finish_day(_1) }
    expect(streak.current).to eq(3)
  end

  it "needs one freeze per missed day: two missed days are saved by two freezes" do
    (-23..-3).each { finish_day(_1) }
    expect(streak).to have_attributes(current: 21, freezes: 1)
    finish_day(0)
    expect(streak).to have_attributes(current: 22, freezes: 1)
  end

  it "earns one freeze per 7 days" do
    (-21..-1).each { finish_day(_1) }
    expect(streak).to have_attributes(current: 21, freezes: 3)
  end

  it "never breaks because today is not finished yet" do
    (-3..-1).each { finish_day(_1) }
    expect(streak.current).to eq(3)
  end

  describe "cheat meals" do
    def cheat_on(offset) = user.food_log_entries.create!(kind: "cheat", meal_type: "dinner", name: "Cheat meal", grams: 1, kcal: 0, protein: 0, fat: 0, carbs: 0, fiber: 0, eaten_on: today + offset)

    it "earns one every 14 days of streak, up to 3, and spending one gives it back when the entry is removed" do
      (-14..-1).each { finish_day(_1) }
      expect(streak.cheats).to eq(1)
      entry = cheat_on(-1)
      expect(streak.cheats).to eq(0)
      entry.destroy!
      expect(streak.cheats).to eq(1)
    end

    it "keeps at most 3 in stock" do
      (-60..-1).each { finish_day(_1) }
      expect(streak.cheats).to eq(3)
    end

    it "does not give any before 14 days" do
      (-13..-1).each { finish_day(_1) }
      expect(streak.cheats).to eq(0)
    end
  end

  it "keeps up to 5 freezes" do
    (-40..-1).each { finish_day(_1) }
    expect(streak.freezes).to eq(5)
  end
end
