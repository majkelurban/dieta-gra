require "rails_helper"

RSpec.describe Energy::Met do
  it "computes Mifflin-St Jeor per sex and the average for unspecified" do
    base = { weight_kg: 80, height_cm: 180, age: 30 }
    expect(described_class.bmr(**base, sex: "male")).to eq(1780.0)
    expect(described_class.bmr(**base, sex: "female")).to eq(1614.0)
    expect(described_class.bmr(**base, sex: "unspecified")).to eq(1697.0)
  end

  it "returns nil without data and never goes below zero" do
    expect(described_class.bmr(weight_kg: nil, height_cm: 180, age: 30)).to be_nil
    expect(described_class.bmr(weight_kg: 80, height_cm: nil, age: 30)).to be_nil
    expect(described_class.bmr(weight_kg: 80, height_cm: 180, age: nil)).to be_nil
    expect(described_class.bmr(weight_kg: 1, height_cm: 80, age: 100, sex: "female")).to eq(0)
  end

  it "computes MET x kg x hours and walking from steps (100 steps/min, MET 3.5)" do
    expect(described_class.kcal(met: 3.5, weight_kg: 80, hours: 1)).to eq(280.0)
    expect(described_class.walking_kcal(steps: 6000, weight_kg: 80)).to eq(200.0) # net of the resting MET 1
    expect(described_class.walking_kcal(steps: 0, weight_kg: 80)).to eq(0.0)
    expect(described_class.walking_kcal(steps: 5000, weight_kg: nil)).to eq(0.0)
  end
end

RSpec.describe Energy::DailyBurn do
  let!(:user) { create_user }

  it "needs a user and a date" do
    expect(described_class.call(user: nil).error).to eq(:user_required)
    expect(described_class.call(user:, date: "x").error).to eq(:invalid_date)
  end

  it "without height and birth year counts only steps and lists what is missing" do
    BodyMeasurement.create!(user:, measured_on: Date.current, weight_kg: 80)
    Steps::Record.call(user:, steps: "6000")
    r = described_class.call(user:)
    expect(r.bmr).to be_nil
    expect(r.total).to eq(200.0)
    expect(r.missing).to eq(%i[height birth_year])
  end

  it "sums life and steps, uses the weight from that day or earlier, and gives the balance" do
    user.user_goal.update!(height_cm: 180, birth_year: Date.current.year - 30, sex: "male")
    BodyMeasurement.create!(user:, measured_on: Date.current - 10, weight_kg: 80)
    BodyMeasurement.create!(user:, measured_on: Date.current + 0, weight_kg: 90)
    Steps::Record.call(user:, steps: "6000", date: Date.current - 1)
    r = described_class.call(user:, date: Date.current - 1)
    expect(r.bmr).to eq(1780.0)
    expect(r.steps).to eq(200.0)
    expect(r.total).to eq(1980.0)
    expect(r.balance).to eq(-1980.0)
    expect(r.missing).to be_empty
  end

  it "has nothing at all for a user without data" do
    r = described_class.call(user:)
    expect(r.total).to be_nil
    expect(r.balance).to be_nil
    expect(r.missing).to eq(%i[weight height birth_year])
  end

  it "has no balance when the BMR is unknown (steps only)" do
    Steps::Record.call(user:, steps: "6000")
    r = described_class.call(user:)
    expect(r.total).to eq(200.0)
    expect(r.balance).to be_nil
  end

  it "clamps an impossible age" do
    user.user_goal.update!(height_cm: 180, birth_year: Date.current.year, sex: "male")
    expect(described_class.call(user:, date: Date.current - 400).bmr).to eq(described_class.call(user:).bmr)
  end

  it "assumes 80 kg when there is no weight yet, so life and steps still show" do
    user.user_goal.update!(height_cm: 180, birth_year: Date.current.year - 30, sex: "male")
    Steps::Record.call(user:, steps: "6000")
    r = described_class.call(user:)
    expect(r.bmr).to eq(1780.0)
    expect(r.total).to eq(1980.0)
    expect(r.missing).to eq(%i[weight])
  end
end

RSpec.describe Energy::DailyBurn, "progress through the day" do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }

  before do
    user.user_goal.update!(height_cm: 180, birth_year: Date.current.year - 30, sex: "male")
    BodyMeasurement.create!(user:, measured_on: Date.current - 400, weight_kg: 80)
  end

  def at(hour, min, &) = travel_to(Time.use_zone(user.time_zone) { Time.zone.now.change(hour:, min:) }, &)

  it "counts the resting burn only for the full quarters of an hour passed today" do
    at(0, 14) { expect(described_class.call(user:).bmr_now).to eq(0) }
    at(6, 0) { expect(described_class.call(user:).bmr_now).to be_within(0.001).of(1780 * 24 / 96.0) }
    at(6, 14) { expect(described_class.call(user:).bmr_now).to be_within(0.001).of(1780 * 24 / 96.0) }
    at(6, 15) { expect(described_class.call(user:).bmr_now).to be_within(0.001).of(1780 * 25 / 96.0) }
    at(23, 59) { expect(described_class.call(user:).bmr_now).to be_within(0.001).of(1780 * 95 / 96.0) }
  end

  it "counts a whole past day and nothing of a future day, and keeps logged steps in full" do
    Steps::Record.call(user:, steps: "6000", date: Date.current)
    at(3, 0) do
      expect(described_class.call(user:, date: Date.current - 1).bmr_now).to eq(1780)
      expect(described_class.call(user:, date: Date.current + 1).bmr_now).to eq(0)
      r = described_class.call(user:)
      expect(r.total_now).to be_within(0.001).of(1780 * 12 / 96.0 + 200)
      expect(r.total).to eq(1980)
      expect(r.balance_now).to be_within(0.001).of(r.eaten - r.total_now)
    end
  end
end

RSpec.describe "Burned kcal on the day screen and the body profile", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create_user }

  before { sign_in(user) }

  it "shows a burned ring instead of protein and prompts for the profile" do
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-ring]").map { _1["data-ring"] }).to eq(%w[kcal burned steps])
    expect(doc.at_css("[data-energy-missing] a")["href"]).to eq(profile_path)
  end

  it "saves the profile and then shows the estimate with a balance" do
    BodyMeasurement.create!(user:, measured_on: Date.current, weight_kg: 80)
    patch body_profile_path, params: { height_cm: "180", birth_year: (Date.current.year - 30).to_s, sex: "male" }
    expect(user.user_goal.reload).to have_attributes(height_cm: 180, sex: "male")
    # Resting burn counts only the quarters of an hour gone so far: at noon sharp, half of the day.
    travel_to(Time.use_zone(user.time_zone) { Time.zone.now.change(hour: 12, min: 7) }) do
      get root_path
    end
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("[data-ring=burned]").text).to include("~890")
    expect(doc.at_css("[data-energy-balance]").text).to include("−890")
    expect(doc.css("[data-energy-missing]")).to be_empty
  end

  it "rejects junk and keeps the old values" do
    patch body_profile_path, params: { height_cm: "10", birth_year: "1990", sex: "male" }
    expect(flash[:alert]).to be_present
    expect(user.user_goal.reload.height_cm).to be_nil
    patch body_profile_path, params: { height_cm: "abc" }
    expect(user.user_goal.reload.height_cm).to be_nil
  end
end
