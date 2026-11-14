require "rails_helper"

RSpec.describe "Measurements", type: :request do
  let!(:user) { create_user }

  def rec(date, **f) = Measurements::Record.call(user:, date:, **f)

  describe Measurements::Record do
    it "upserts a day, takes commas, and never wipes with blanks" do
      expect(rec(Date.current, weight_kg: "81,5", waist_cm: "")).to be_success
      expect(rec(Date.current, waist_cm: "90", weight_kg: "")).to be_success
      expect(user.body_measurements.sole).to have_attributes(weight_kg: 81.5, waist_cm: 90)
    end

    it "rejects junk, out-of-range, nothing, future dates and anonymous callers" do
      expect(rec(Date.current, weight_kg: "abc").error).to eq(:invalid)
      expect(rec(Date.current, weight_kg: "5").error).to eq(:invalid)
      expect(rec(Date.current, waist_cm: "999").error).to eq(:invalid)
      expect(rec(Date.current, weight_kg: "").error).to eq(:nothing_given)
      expect(rec(Date.current + 1, weight_kg: "80").error).to eq(:bad_date)
      expect(Measurements::Record.call(user: nil, weight_kg: "80").error).to eq(:user_required)
      expect(user.body_measurements.count).to eq(0)
    end

    it "ignores unknown fields" do
      expect(rec(Date.current, hacked: "1", weight_kg: "80")).to be_success
      expect(rec(Date.current - 1, hacked: "1").error).to eq(:nothing_given)
    end

    it "enforces at least one value and the range in the database too" do
      expect { BodyMeasurement.new(user:, measured_on: Date.current).save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
      expect { BodyMeasurement.new(user:, measured_on: Date.current, weight_kg: 5).save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe Measurements::Trend do
    it "smooths weight over 7 days and leaves circumferences raw" do
      [ 80, 82, 81 ].each_with_index { |w, i| rec(Date.current - 2 + i, weight_kg: w, waist_cm: 90 - i) }
      weights = described_class.call(user:, field: :weight_kg, days: 30).map(&:last)
      expect(weights).to eq([ 80, 81, 81 ])
      expect(described_class.call(user:, field: :waist_cm, days: 30).map(&:last)).to eq([ 90, 89, 88 ])
      expect(described_class.call(user:, field: :nope)).to eq([])
      expect(described_class.call(user:, field: :weight_kg, days: 1).size).to eq(2)
    end
  end

  describe Measurements::Compare do
    it "gives the change since the first measurement and skips single points" do
      rec(Date.current - 30, weight_kg: 90, waist_cm: 100)
      rec(Date.current, weight_kg: 86.5, hips_cm: 99)
      result = described_class.call(user:)
      expect(result[:weight_kg]).to eq(from: 90, to: 86.5, delta: -3.5)
      expect(result).not_to have_key(:waist_cm)
      expect(described_class.call(user:, from: Date.current - 5)).to eq({})
    end
  end

  describe "screen" do
    before { sign_in(user) }

    it "saves a quick weight, the full form, the goals, and draws the chart" do
      post measurements_path, params: { m: { weight_kg: "85,2" } }
      post measurements_path, params: { measured_on: (Date.current - 7).iso8601, m: { weight_kg: "86", waist_cm: "95", belly_cm: "104" } }
      post measurements_path, params: { m: { weight_kg: "x" } }
      expect(flash[:alert]).to be_present
      patch goals_measurements_path, params: { goal: { weight_goal_kg: "79,5", waist_goal_cm: "88", belly_goal_cm: "" } }
      expect(user.user_goal.reload).to have_attributes(weight_goal_kg: 79.5, waist_goal_cm: 88, belly_goal_cm: nil)
      patch goals_measurements_path, params: { goal: { waist_goal_cm: "5" } }
      expect(flash[:alert]).to be_present
      get measurements_path
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-measurement-chart]").size).to eq(1)
      expect(doc.css("[data-since-start]").text).to include("−0,8").or include("−0.8")
      expect(doc.css("[data-history] li").size).to eq(2)
      get measurements_path(field: "waist_cm", days: 30)
      expect(response).to have_http_status(:ok)
      get measurements_path(field: "'; drop", days: 9)
      expect(response).to have_http_status(:ok)
    end

    it "keeps each user's data private" do
      other = create_user(email_address: "z@example.com")
      Measurements::Record.call(user: other, weight_kg: "137,7")
      get measurements_path
      expect(response.body).not_to include("137")
    end

    it "is linked from the profile" do
      get profile_path
      expect(response.body).to include(measurements_path)
    end
  end
end

RSpec.describe "Measurements silhouette", type: :request do
  it "draws a line layer for every circumference, wires the fields to it and lets you pick a past date" do
    user = create_user
    sign_in(user)
    get measurements_path
    doc = Nokogiri::HTML(response.body)
    fields = doc.css("svg[data-silhouette] line[data-field]").map { _1["data-field"] }.uniq
    expect(fields).to match_array(BodyMeasurement::CIRCUMFERENCES.map(&:to_s))
    BodyMeasurement::CIRCUMFERENCES.each do |f|
      expect(doc.at_css("#m_#{f}")["data-silhouette-field-param"]).to eq(f.to_s)
    end
    expect(doc.css("button[data-silhouette-from-param]").size).to eq(3)
    expect(doc.at_css("input[name=measured_on]")["max"]).to eq(Date.current.iso8601)
    post measurements_path, params: { measured_on: (Date.current - 3).iso8601, m: { waist_cm: "91" } }
    expect(user.body_measurements.sole.measured_on).to eq(Date.current - 3)
  end
end
