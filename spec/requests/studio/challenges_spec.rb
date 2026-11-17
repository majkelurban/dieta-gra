require "rails_helper"

RSpec.describe "Challenges", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:other) { create_user(email_address: "o@example.com", role: "creator") }
  let!(:plain) { create_user(email_address: "p@example.com") }
  let(:today) { FoodLog::Entries.today_for(plain) }

  def make(user = creator, **o)
    Challenges::Save.call(user:, name: "Protein", starts_on: today - 1, ends_on: today + 10, metric: "protein", comparator: "min", threshold: "100", days_required: "2", **o).challenge
  end

  def log(user, date, protein, created_at: Time.current)
    FoodLogEntry.create!(user:, eaten_on: date, meal_type: "lunch", kind: "product", name: "x", grams: 100, kcal: 100, protein:, fat: 0, carbs: 0, created_at:)
  end

  it "403s normal users from the Studio, scopes creators to own challenges" do
    sign_in(plain)
    get studio_challenges_path
    expect(response).to have_http_status(:forbidden)
    delete session_path
    theirs = make(other, name: "Theirs")
    sign_in(creator)
    get edit_studio_challenge_path(theirs)
    expect(response).to have_http_status(:not_found)
  end

  it "creates via the form, rejects bad rules, publishes" do
    sign_in(creator)
    post studio_challenges_path, params: { challenge: { name: "21d", description: "d", starts_on: today.iso8601, ends_on: (today + 20).iso8601, metric: "protein", comparator: "min", threshold: "110", days_required: "21" } }
    c = creator.challenges.find_by!(name: "21d")
    expect(c.rules).to include("threshold" => 110.0, "days_required" => 21)
    post studio_challenges_path, params: { challenge: { name: "Bad", starts_on: today.iso8601, ends_on: today.iso8601, metric: "luck", comparator: "min", threshold: "x", days_required: "5" } }
    expect(response).to have_http_status(:unprocessable_content)
    post publish_studio_challenge_path(c)
    expect(c.reload.visibility).to eq("public")
  end

  it "freezes rules once someone joined" do
    c = make
    Challenges::SetVisibility.call(user: creator, challenge: c, public: true)
    Challenges::Join.call(user: plain, challenge_id: c.id)
    res = Challenges::Save.call(user: creator, challenge: c, name: "Protein", starts_on: c.starts_on, ends_on: c.ends_on, metric: "protein", comparator: "min", threshold: "50", days_required: "2")
    expect(res.error).to eq(:locked)
    expect(Challenges::Save.call(user: creator, challenge: c, name: "Protein 2", starts_on: c.starts_on, ends_on: c.ends_on, metric: "protein", comparator: "min", threshold: "100", days_required: "2")).to be_success
  end

  it "joins only visible, running challenges, once" do
    c = make
    expect(Challenges::Join.call(user: plain, challenge_id: c.id).error).to eq(:not_found)
    Challenges::SetVisibility.call(user: creator, challenge: c, public: true)
    sign_in(plain)
    get challenges_path
    expect(response.body).to include("Protein")
    expect { post join_challenge_path(c); post join_challenge_path(c) }.to change(ChallengeParticipation, :count).by(1)
    old = make(name: "Old").tap { _1.update_columns(starts_on: today - 30, ends_on: today - 5, visibility: "public") }
    expect(Challenges::Join.call(user: plain, challenge_id: old.id).error).to eq(:ended)
  end

  it "counts days on time, ignores back-dated entries and entries before joining, and finishes" do
    c = make
    Challenges::SetVisibility.call(user: creator, challenge: c, public: true)
    part = Challenges::Join.call(user: plain, challenge_id: c.id).participation
    log(plain, today, 120)
    log(plain, today - 1, 150, created_at: Time.current)
    expect(Challenges::Progress.call(part).days_ok).to eq(1)
    part.reload
    expect(part.finished_at).to be_nil
    log(plain, today, 5)
    old = log(plain, today - 1, 200)
    old.update_columns(created_at: part.joined_at - 1.hour)
    expect(Challenges::Progress.call(part).days_ok).to eq(1)
    part.update_columns(joined_at: part.joined_at - 2.days)
    old.update_columns(created_at: part.joined_at - 1.hour) # keep it created before joining, whatever the time of day
    log(plain, today - 1, 100, created_at: Time.current)
    res = Challenges::Progress.call(part)
    expect(res.days_ok).to eq(1)
  end

  it "max challenges need a positive total and stay within the limit" do
    c = Challenges::Save.call(user: creator, name: "Light", starts_on: today, ends_on: today + 5, metric: "fat", comparator: "max", threshold: "50", days_required: "1").challenge
    Challenges::SetVisibility.call(user: creator, challenge: c, public: true)
    part = Challenges::Join.call(user: plain, challenge_id: c.id).participation
    expect(Challenges::Progress.call(part).days_ok).to eq(0)
    FoodLogEntry.create!(user: plain, eaten_on: today, meal_type: "lunch", kind: "product", name: "x", grams: 100, kcal: 100, protein: 0, fat: 40, carbs: 0)
    res = Challenges::Progress.call(part)
    expect(res.finished).to be(true)
    expect(part.reload.finished_at).to be_nil
    Challenges::Refresh.call(user: plain)
    expect(part.reload.finished_at).to be_present
  end

  it "stores progress when a product is logged and when it is removed, and a GET never writes" do
    c = Challenges::Save.call(user: creator, name: "Protein", starts_on: today, ends_on: today + 5, metric: "protein", comparator: "min", threshold: "100", days_required: "1").challenge
    Challenges::SetVisibility.call(user: creator, challenge: c, public: true)
    part = Challenges::Join.call(user: plain, challenge_id: c.id).participation
    product = create_product(name: "Whey", protein_100g: 80, kcal_100g: 400)
    entry = FoodLog::LogProduct.call(user: plain, product:, grams: 200, meal_type: "lunch").entry
    expect(part.reload.progress["days_ok"]).to eq(1)
    expect(part.finished_at).to be_present
    sign_in(plain)
    expect { get challenges_path }.not_to(change { part.reload.updated_at })
    expect(response.body).to include("1 / 1")
    FoodLog::RemoveEntry.call(user: plain, entry:)
    expect(part.reload.progress["days_ok"]).to eq(0)
    expect(part.finished_at).to be_present
  end
end
