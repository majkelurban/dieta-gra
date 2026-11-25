require "rails_helper"

RSpec.describe Game::Bosses do
  let(:user) { create_user }
  let(:today) { FoodLog::Entries.today_for(user) }

  def weigh(kg, on: today) = user.body_measurements.find_or_initialize_by(measured_on: on).tap { _1.update!(weight_kg: kg) }

  def set_goal(mode:, kg:) = user.user_goal.update!(goal_mode: mode, weight_goal_kg: kg)

  it "counts bosses as round(2 * sqrt(kg)), between 3 and 20" do
    expect([ 1, 5, 10, 20, 40, 80, 400 ].map { described_class.count_for(_1) }).to eq([ 3, 4, 6, 9, 13, 18, 20 ])
  end

  it "builds nothing without a goal weight, a mode or a measurement" do
    described_class.call(user:)
    expect(user.game_bosses).to be_empty
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    expect(user.game_bosses).to be_empty
  end

  it "builds bosses from the current weight to the goal, the last one is the finale" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    bosses = user.game_bosses.order(:position)
    expect(bosses.size).to eq(6)
    expect(bosses.last).to have_attributes(final: true, name: "Cień Dawnej Wagi", to_value: 80)
    expect(bosses.first.from_value).to eq(90)
    expect(bosses.map(&:to_value)).to eq(bosses.map(&:to_value).sort.reverse)
  end

  it "defeats bosses in order as the weight drops and pays XP once" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    weigh(86, on: today)
    expect { described_class.call(user:); described_class.call(user:) }.to change { user.game_events.where(kind: "boss").count }.by(2)
    expect(user.game_bosses.defeated.count).to eq(2)
  end

  it "does not take a defeated boss back when the weight goes up again" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    weigh(86)
    described_class.call(user:)
    weigh(95, on: today + 1)
    described_class.call(user:)
    expect(user.game_bosses.defeated.count).to eq(2)
  end

  it "pays the finale with its own kind" do
    weigh(82)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    weigh(79)
    described_class.call(user:)
    expect(user.game_bosses.alive).to be_empty
    expect(user.game_events.where(kind: "boss_final").count).to eq(1)
  end

  it "builds gain bosses upwards" do
    weigh(70)
    set_goal(mode: "gain", kg: 75)
    described_class.call(user:)
    expect(user.game_bosses.pluck(:mode).uniq).to eq([ "gain" ])
    weigh(72)
    described_class.call(user:)
    expect(user.game_bosses.defeated).not_to be_empty
  end

  it "keeps defeated bosses and rebuilds only the live ones when the goal changes" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    weigh(86)
    described_class.call(user:)
    done = user.game_bosses.defeated.pluck(:id)
    set_goal(mode: "lose", kg: 70)
    described_class.call(user:)
    expect(user.game_bosses.defeated.pluck(:id)).to match_array(done)
    expect(user.game_bosses.order(:position).last).to have_attributes(final: true, to_value: 70)
    expect(user.game_bosses.pluck(:position)).to eq((1..user.game_bosses.count).to_a)
  end

  it "does not defeat old lose bosses with a gain weight after a mode switch" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    weigh(92, on: today + 1)
    set_goal(mode: "gain", kg: 100)
    described_class.call(user:)
    expect(user.game_bosses.alive.pluck(:mode).uniq).to eq([ "gain" ])
    expect(user.game_events.where(kind: %w[boss boss_final])).to be_empty
  end

  it "drops live bosses when the new goal is already reached" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    set_goal(mode: "lose", kg: 95)
    described_class.call(user:)
    expect(user.game_bosses.alive).to be_empty
  end

  it "continues the names after defeated bosses when the goal changes" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    described_class.call(user:)
    weigh(86)
    described_class.call(user:)
    set_goal(mode: "lose", kg: 70)
    described_class.call(user:)
    alive = user.game_bosses.alive.order(:position)
    expect(alive.first.name).not_to eq(Game::BossNames::LOSE.first)
    expect(alive.last.name).to eq(Game::BossNames::LOSE.last)
  end

  it "does nothing through the hook when the module is off" do
    weigh(90)
    set_goal(mode: "lose", kg: 80)
    user.user_modules.find_or_create_by!(name: "gamification").update!(enabled: false)
    Game::Hooks.bosses(user)
    expect(user.game_bosses).to be_empty
  end
end

RSpec.describe GameBoss do
  it "shows the life left from the best weight" do
    boss = described_class.new(mode: "lose", from_value: 90, to_value: 86)
    expect([ 90, 88, 86, 80 ].map { boss.life_percent(_1) }).to eq([ 100, 50, 0, 0 ])
  end
end
