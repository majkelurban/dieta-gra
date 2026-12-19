require "rails_helper"

RSpec.describe Game::Achievements do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create_user }

  # Meals are created "now"; pin the clock to midday so the night-owl window (23:00-04:59) cannot leak into these specs.
  around { |example| travel_to(Time.zone.now.change(hour: 12)) { example.run } }

  def slugs = user.achievements.reload.pluck(:slug)

  def log_meals(count)
    count.times { |i| FoodLogEntry.insert_all!([ entry_attrs(i) ]) }
  end

  def entry_attrs(i)
    { user_id: user.id, eaten_on: Date.current, meal_type: "snack", kind: "product", name: "Apple #{i}", grams: 100, kcal: 50, protein: 0, fat: 0, carbs: 10, created_at: Time.current, updated_at: Time.current }
  end

  it "grants nothing for an empty account" do
    expect(described_class.call(user:)).to eq([])
  end

  it "grants the first meal badge once, with today's date, and is idempotent" do
    log_meals(1)
    expect(described_class.call(user:).map(&:slug)).to eq([ "first_meal" ])
    expect(described_class.call(user:)).to eq([])
    expect(user.achievements.find_by(slug: "first_meal").earned_on).to eq(FoodLog::Entries.today_for(user))
  end

  it "does nothing when the module is off" do
    log_meals(1)
    Users::SetModule.call(user:, name: "gamification", enabled: false)
    expect(described_class.call(user:)).to eq([])
    expect(slugs).to be_empty
  end

  it "never takes a badge back when the data goes away" do
    log_meals(1)
    described_class.call(user:)
    user.food_log_entries.delete_all
    described_class.call(user:)
    expect(slugs).to include("first_meal")
  end

  it "grants 50 meals only at 50" do
    log_meals(49)
    described_class.call(user:)
    expect(slugs).not_to include("meals_50")
    log_meals(1)
    described_class.call(user:)
    expect(slugs).to include("meals_50")
  end

  it "counts a cheat meal for the hidden cheat badge but not as a meal" do
    FoodLogEntry.insert_all!([ entry_attrs(0).merge(kind: "cheat", grams: 1, kcal: 0) ])
    described_class.call(user:)
    expect(slugs).to eq([ "first_cheat" ])
  end

  it "grants the night owl badge by the user's own clock" do
    log_meals(1)
    user.update_column(:time_zone, "Pacific/Tongatapu")
    user.food_log_entries.update_all(created_at: Time.utc(2026, 1, 1, 10, 30)) # 23:30 in Tonga (UTC+13)
    described_class.call(user:)
    expect(slugs).to include("night_owl")
  end

  it "does not grant night owl for a daytime meal" do
    log_meals(1)
    user.food_log_entries.update_all(created_at: Time.utc(2026, 1, 1, 12, 0))
    user.update_column(:time_zone, "UTC")
    described_class.call(user:)
    expect(slugs).not_to include("night_owl")
  end

  it "grants the waist badge at -5 cm since the first measurement" do
    Measurements::Record.call(user:, date: Date.current - 10, weight_kg: 100, waist_cm: 100)
    Measurements::Record.call(user:, date: Date.current - 1, weight_kg: 98, waist_cm: 95.5)
    described_class.call(user:)
    expect(slugs).not_to include("waist_minus_5")
    Measurements::Record.call(user:, date: Date.current, waist_cm: 95)
    described_class.call(user:)
    expect(slugs).to include("waist_minus_5")
  end

  it "rejects a slug that is not in the catalogue" do
    expect(user.achievements.build(slug: "typo", earned_on: Date.current)).not_to be_valid
  end

  it "does not count a meal logged at 00:30 as a daytime one, and a noon meal not at all" do
    user.update_column(:time_zone, "UTC")
    log_meals(1)
    user.food_log_entries.update_all(created_at: Time.utc(2026, 1, 1, 0, 30))
    described_class.call(user:)
    expect(slugs).to include("night_owl")
  end

  it "stops early when everything is earned" do
    described_class::CATALOGUE.each { |b| user.achievements.create!(slug: b.slug, earned_on: Date.current) }
    expect(described_class::Facts).not_to receive(:new)
    expect(described_class.call(user:)).to eq([])
  end

  it "counts defeated bosses but not maintain seasons" do
    attrs = { user_id: user.id, mode: "maintain", name: "S", position: 1, from_value: 80, to_value: 80, final: false, started_on: Date.current, defeated_on: Date.current }
    GameBoss.new(attrs).save!(validate: false)
    expect(described_class::Facts.new(user).bosses_defeated).to eq(0)
    GameBoss.new(attrs.merge(mode: "lose", position: 2)).save!(validate: false)
    expect(described_class::Facts.new(user).bosses_defeated).to eq(1)
  end

  it "grants workout badges from game events" do
    user.game_events.create!(kind: "workout_finished", key: "workout:1", xp: 40, occurred_on: Date.current)
    described_class.call(user:)
    expect(slugs).to include("first_workout")
    expect(slugs).not_to include("workouts_10")
  end

  it "remembers the new badges of the request for the toast" do
    Current.reset
    log_meals(1)
    described_class.call(user:)
    expect(Current.badges_gained).to eq([ "first_meal" ])
  ensure
    Current.reset
  end

  it "has a pl and en name, hint and icon for every badge" do
    %i[pl en].each do |loc|
      described_class::CATALOGUE.each do |b|
        %w[names hints icons].each { |k| expect(I18n.t("game.badges.#{k}.#{b.slug}", locale: loc, default: nil)).to be_present }
      end
    end
  end

  it "has a unique slug and a known rarity for every badge" do
    expect(described_class::CATALOGUE.map(&:slug).uniq.size).to eq(described_class::CATALOGUE.size)
    expect(described_class::CATALOGUE.map(&:rarity) - described_class::RARITIES).to be_empty
    expect(described_class::RARITY_CLASSES.keys).to match_array(described_class::RARITIES)
  end
end
