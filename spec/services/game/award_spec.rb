require "rails_helper"

RSpec.describe Game::Award do
  let(:user) { create_user }
  let(:day) { Date.current }

  before { Current.reset }
  after { Current.reset }

  def award(key: "k1", kind: :meal_eaten, **opts) = described_class.call(user:, kind:, key:, date: day, **opts)

  it "pays the XP of the kind once per key and updates the cached profile" do
    expect(award).to eq(10)
    expect(award).to eq(0)
    expect(user.game_events.count).to eq(1)
    expect(user.reload.game_profile).to have_attributes(xp_total: 10, level: 1)
  end

  it "raises the level at the threshold and remembers it for the toast" do
    4.times { |i| award(kind: :personal_record, key: "r#{i}") }
    expect(user.reload.game_profile).to have_attributes(xp_total: 100, level: 2)
    expect(Current.level_up).to eq(2)
    expect(Current.xp_gained).to eq(100)
  end

  it "does nothing when the gamification module is off" do
    Users::SetModule.call(user:, name: "gamification", enabled: false)
    expect(award).to eq(0)
    expect(user.game_events).to be_empty
  end

  it "stops paying after the daily cap of a kind, but not on another day" do
    cap = Game::Rules::DAILY_CAP[:workout_finished]
    (cap + 1).times { |i| award(kind: :workout_finished, key: "w#{i}") }
    expect(user.game_events.count).to eq(cap)
    described_class.call(user:, kind: :workout_finished, key: "later", date: day + 1)
    expect(user.game_events.count).to eq(cap + 1)
  end

  it "grows and shrinks a variable award, and xp 0 takes it back" do
    award(kind: :steps_goal, key: "steps:1", xp: 10)
    expect(award(kind: :steps_goal, key: "steps:1", xp: 20)).to eq(10)
    expect(user.reload.game_profile.xp_total).to eq(20)
    expect(award(kind: :steps_goal, key: "steps:1", xp: 0)).to eq(-20)
    expect(user.reload.game_profile.xp_total).to eq(0)
  end

  it "rejects an unknown kind at the model" do
    expect(user.game_events.build(kind: "bogus", key: "x", xp: 1, occurred_on: day)).not_to be_valid
  end
end

RSpec.describe Game::Revoke do
  it "takes the event back, also with the module off" do
    user = create_user
    Game::Award.call(user:, kind: :meal_eaten, key: "a", date: Date.current)
    Users::SetModule.call(user:, name: "gamification", enabled: false)
    expect(described_class.call(user:, key: "a")).to eq(10)
    expect(user.reload.game_profile.xp_total).to eq(0)
    expect(described_class.call(user:, key: "a")).to eq(0)
  end
end
