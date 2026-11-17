require "rails_helper"

RSpec.describe "Supplements services" do
  let!(:user) { create_user }

  def make(**attrs) = Supplements::Save.call(user:, name: "Vit D", **attrs).supplement

  it "creates, rejects duplicates among active ones and blank names" do
    expect(Supplements::Save.call(user:, name: " Vit  D ", stock: "30", units_per_day: "1,5").supplement).to have_attributes(name: "Vit D", stock: 30, units_per_day: 1.5)
    expect(Supplements::Save.call(user:, name: "vit d")).not_to be_success
    expect(Supplements::Save.call(user:, name: " ")).not_to be_success
    expect(Supplements::Save.call(user:, name: "X", stock: "")).to be_success
  end

  it "ticks and unticks, moving the stock and refusing old dates" do
    s = make(stock: "10", units_per_day: "2")
    expect(Supplements::Toggle.call(user:, supplement: s)).to be_success
    expect(s.reload.stock).to eq(8)
    expect(Supplements::Toggle.call(user:, supplement: s)).to be_success
    expect(s.reload.stock).to eq(10)
    expect(SupplementLog.count).to eq(0)
    expect(Supplements::Toggle.call(user:, supplement: s, date: Date.current - 30).error).to eq(:bad_date)
    expect(Supplements::Toggle.call(user:, supplement: s, date: Date.current + 1).error).to eq(:bad_date)
  end

  it "never takes the stock below zero and gives back only what was taken" do
    s = make(stock: "1", units_per_day: "2")
    Supplements::Toggle.call(user:, supplement: s)
    expect(s.reload.stock).to eq(0)
    Supplements::Toggle.call(user:, supplement: s)
    expect(s.reload.stock).to eq(1)
  end

  it "works without a tracked stock" do
    s = make
    Supplements::Toggle.call(user:, supplement: s)
    expect(s.reload.stock).to be_nil
    expect(s.logs.count).to eq(1)
  end

  it "warns when the days left drop to the threshold" do
    s = make(stock: "14", units_per_day: "2", reorder_days: "7")
    expect(s.days_left).to eq(7)
    expect(Supplements::DayStatus.call(user:).low).to eq([ s ])
    Supplements::Restock.call(user:, supplement: s, quantity: "10")
    expect(s.reload.stock).to eq(24)
    expect(Supplements::DayStatus.call(user:).low).to be_empty
    expect(Supplements::Restock.call(user:, supplement: s, quantity: "-1")).not_to be_success
    expect(Supplements::Restock.call(user:, supplement: s, quantity: "abc")).not_to be_success
  end

  it "does not touch other users' supplements and hides archived ones" do
    s = make
    other = create_user(email_address: "o@example.com")
    expect(Supplements::Toggle.call(user: other, supplement: s).error).to eq(:not_found)
    expect(Supplements::Archive.call(user: other, supplement: s).error).to eq(:not_found)
    Supplements::Archive.call(user:, supplement: s)
    expect(Supplements::DayStatus.call(user:).rows).to be_empty
    expect(Supplements::Save.call(user:, name: "Vit D")).to be_success
  end
end

RSpec.describe "Supplements screen", type: :request do
  it "lists, ticks, warns about low stock and adds to a shopping list" do
    user = create_user
    sign_in(user)
    s = Supplements::Save.call(user:, name: "Magnesium", stock: "3", units_per_day: "1").supplement
    list = user.shopping_lists.create!(name: "Week", from_date: Date.current, to_date: Date.current)
    get supplements_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-supplement-id]").size).to eq(1)
    expect(doc.css("[data-low-stock]")).not_to be_empty
    post toggle_supplement_path(s)
    expect(s.reload.stock).to eq(2)
    post shop_supplement_path(s, list_id: list.id)
    expect(list.items.sole.name).to eq("Magnesium")
    post restock_supplement_path(s, quantity: "30")
    expect(s.reload.stock).to eq(32)
    patch supplement_path(s, supplement: { name: "Mg", time_of_day: "evening" })
    expect(s.reload).to have_attributes(name: "Mg", time_of_day: "evening")
    get profile_path
    expect(response.body).to include("data-supplements-link")
    delete supplement_path(s)
    expect(s.reload.active).to be(false)
  end

  it "hides everything when the module is off and blocks other users' records" do
    user = create_user
    sign_in(user)
    other_s = Supplements::Save.call(user: create_user(email_address: "o@example.com"), name: "Zinc").supplement
    post toggle_supplement_path(other_s)
    expect(response).to have_http_status(:not_found)
    user.user_modules.find_by(name: "supplements").update!(enabled: false)
    get supplements_path
    expect(response).to have_http_status(:not_found)
    get profile_path
    expect(response.body).not_to include("data-supplements-link")
  end
end

RSpec.describe "Supplement form labels", type: :request do
  it "says save changes when editing and add supplement when new" do
    user = create_user
    sign_in(user)
    s = Supplements::Save.call(user:, name: "Zinc").supplement
    get edit_supplement_path(s)
    expect(response.body).to include("Zapisz zmiany")
    expect(Nokogiri::HTML(response.body).at_css("input[type=submit]")["value"]).to eq("Zapisz zmiany")
    get new_supplement_path
    expect(response.body).to include("Dodaj suplement")
  end
end

RSpec.describe "Supplements on the day view", type: :request do
  it "ticks on the plan, not on the supplements tab" do
    user = create_user
    sign_in(user)
    today = FoodLog::Entries.today_for(user)
    s = Supplements::Save.call(user:, name: "Omega", stock: "5").supplement
    get supplements_path
    expect(response.body).not_to include(toggle_supplement_path(s))
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-supplements-day] [data-supplement-id]").size).to eq(1)
    get root_path(date: today - 1)
    expect(Nokogiri::HTML(response.body).css("[data-supplements-day] [data-supplement-id]").size).to eq(1)
    post toggle_supplement_path(s, date: today.iso8601)
    expect(s.reload.stock).to eq(4)
    get root_path(date: today - 30)
    expect(Nokogiri::HTML(response.body).css("[data-supplements-day]")).to be_empty
    post toggle_supplement_path(s, date: "junk")
    expect(s.reload.stock).to eq(4)
  end
end

RSpec.describe "Supplements by time of day on the day view", type: :request do
  it "is collapsible, below food, and ticks a whole time of day" do
    user = create_user
    sign_in(user)
    a = Supplements::Save.call(user:, name: "A", time_of_day: "morning", stock: "5").supplement
    b = Supplements::Save.call(user:, name: "B", time_of_day: "morning", stock: "5").supplement
    c = Supplements::Save.call(user:, name: "C", time_of_day: "evening").supplement
    today = FoodLog::Entries.today_for(user)
    get root_path(date: today - 1)
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("details[data-supplements-day]")).to be_present
    expect(response.body.index("data-supplements-day")).to be > response.body.index("data-food-section")
    expect(doc.css("[data-supplement-group]").map { _1["data-supplement-group"] }).to eq(%w[morning evening])
    post toggle_supplement_path(a)
    post take_group_supplements_path(time_of_day: "morning", date: today.iso8601)
    expect([ a.reload.stock, b.reload.stock ]).to eq([ 4, 4 ])
    expect(SupplementLog.count).to eq(2)
    post take_group_supplements_path(time_of_day: "morning")
    expect(SupplementLog.count).to eq(0)
    expect([ a.reload.stock, b.reload.stock, c.reload.stock ]).to eq([ 5, 5, nil ])
    post take_group_supplements_path(time_of_day: "bogus")
    expect(SupplementLog.count).to eq(0)
  end
end
