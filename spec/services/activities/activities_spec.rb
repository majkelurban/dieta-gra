require "rails_helper"

RSpec.describe "Activities" do
  let(:user) { create_user }
  let(:other) { create_user(email_address: "b@example.com") }

  it "computes net kcal per sport: (MET - 1) x kg x hours" do
    expect(Energy::Sports.kcal(sport: "cycling", minutes: 60, weight_kg: 80)).to be_within(0.01).of(480.0)
    expect(Energy::Sports.kcal(sport: "yoga", minutes: 30, weight_kg: 80)).to be_within(0.01).of(52.0)
    expect(Energy::Sports.kcal(sport: "walking", minutes: 30, weight_kg: 80)).to eq(0.0)
    expect(Energy::Sports.kcal(sport: "cycling", minutes: 0, weight_kg: 80)).to eq(0.0)
  end

  describe Activities::Record do
    it "records minutes, also as '45 min', several per day" do
      expect(described_class.call(user:, sport: "cycling", minutes: "45 min")).to be_success
      expect(described_class.call(user:, sport: "cycling", minutes: "20")).to be_success
      expect(user.activity_logs.sum(:minutes)).to eq(65)
    end

    it "rejects junk, zero, over 24 h, unknown sport, no user and a bad date" do
      expect(described_class.call(user:, sport: "cycling", minutes: "abc").error).to eq(:minutes)
      expect(described_class.call(user:, sport: "cycling", minutes: "0").error).to eq(:minutes)
      expect(described_class.call(user:, sport: "cycling", minutes: "1441").error).to eq(:minutes)
      expect(described_class.call(user:, sport: "chess", minutes: "30").error).to eq(:sport)
      expect(described_class.call(user: nil, sport: "yoga", minutes: "30").error).to eq(:user_required)
      expect(described_class.call(user:, sport: "yoga", minutes: "30", date: "x").error).to eq(:invalid_date)
    end
  end

  it "adds activity kcal to the day's burn, only for that user and date" do
    user.user_goal.update!(height_cm: 180, birth_year: Date.current.year - 30, sex: "male")
    Activities::Record.call(user:, sport: "cycling", minutes: "60")
    Activities::Record.call(user: other, sport: "cycling", minutes: "60")
    Activities::Record.call(user:, sport: "cycling", minutes: "60", date: Date.current - 1)
    r = Energy::DailyBurn.call(user:)
    expect(r.workouts.size).to eq(1)
    expect(r.total).to be_within(0.01).of(1780.0 + 480.0)
  end
end

RSpec.describe "Activity logs", type: :request do
  let!(:user) { create_user }

  before { sign_in(user) }

  it "adds via a quick button, shows the entry on top, and removes it" do
    post activity_logs_path, params: { sport: "cycling", quick: "30" }
    expect(user.activity_logs.pluck(:minutes)).to eq([ 30 ])
    get exercises_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("[data-today-activity]")).to be_present
    expect(response.body.index("data-today-activity")).to be < response.body.index("data-add-activity")
    delete activity_log_path(user.activity_logs.first)
    expect(user.activity_logs.count).to eq(0)
  end

  it "puts the add-custom tile first in the list and does not delete someone else's entry" do
    Exercises::SeedGlobal.call
    get catalog_exercises_path
    expect(Nokogiri::HTML(response.body).css("ul.divide-y li").first.text).to include(I18n.t("activity.add_custom"))
    other = create_user(email_address: "b@example.com")
    log = other.activity_logs.create!(performed_on: Date.current, sport: "yoga", minutes: 10)
    expect { delete activity_log_path(log) }.not_to change(ActivityLog, :count)
  end

  it "shows an error for bad minutes" do
    post activity_logs_path, params: { sport: "cycling", minutes: "x" }
    expect(user.activity_logs.count).to eq(0)
    expect(flash[:alert]).to eq(I18n.t("activity.errors.minutes"))
  end
end
