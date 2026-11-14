require "rails_helper"

RSpec.describe "Shopping lists", type: :request do
  let(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice") }
  let(:day) { Date.current + 1 }

  before do
    sign_in(user)
    MealPlans::AddProductEntry.call(user:, product: rice, grams: 200, planned_on: day, meal_type: "lunch")
  end

  it "is linked from the profile, makes a list, shows it by category, ticks and adds items" do
    get profile_path
    expect(response.body).to include(shopping_lists_path)
    post shopping_lists_path, params: { from: day.iso8601, to: day.iso8601 }
    list = user.shopping_lists.sole
    expect(response).to redirect_to(shopping_list_path(list))
    get shopping_list_path(list)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-shopping-group]")).not_to be_empty
    expect(doc.at_css("[data-shopping-counter]").text.strip).to eq("0/1")
    patch shopping_list_item_path(list, list.items.first)
    expect(list.items.first.reload.bought).to be(true)
    post shopping_list_items_path(list), params: { name: "Salt", quantity: "1" }
    expect(list.items.count).to eq(2)
    post shopping_list_items_path(list), params: { name: " " }
    expect(flash[:alert]).to be_present
    post regenerate_shopping_list_path(list)
    expect(response).to redirect_to(shopping_list_path(list))
  end

  it "refuses bad ranges, empty plans and other users' lists" do
    post shopping_lists_path, params: { from: "nope", to: "x" }
    expect(flash[:alert]).to be_present
    post shopping_lists_path, params: { from: (day + 3).iso8601, to: (day + 4).iso8601 }
    expect(flash[:alert]).to be_present
    other = create_user(email_address: "o@example.com")
    foreign = other.shopping_lists.create!(name: "x", from_date: day, to_date: day)
    get shopping_list_path(foreign)
    expect(response).to have_http_status(:not_found)
    post regenerate_shopping_list_path(foreign)
    expect(response).to have_http_status(:not_found)
    post shopping_list_items_path(foreign), params: { name: "y" }
    expect(response).to have_http_status(:not_found)
  end
end

RSpec.describe "Shopping lists, several and delete", type: :request do
  let(:user) { create_user }
  let(:day) { Date.current + 1 }

  before do
    sign_in(user)
    rice = create_product(owner: user, name: "Rice")
    MealPlans::AddProductEntry.call(user:, product: rice, grams: 200, planned_on: day, meal_type: "lunch")
  end

  it "keeps several lists, shows them as links and deletes one with its items" do
    post shopping_lists_path, params: { from: day.iso8601, to: day.iso8601 }
    post shopping_lists_path, params: { from: day.iso8601, to: (day + 1).iso8601 }
    expect(user.shopping_lists.count).to eq(2)
    get shopping_lists_path
    expect(Nokogiri::HTML(response.body).css("[data-shopping-lists] li").size).to eq(2)
    list = user.shopping_lists.first
    delete shopping_list_path(list)
    expect(response).to redirect_to(shopping_lists_path)
    expect(user.shopping_lists.count).to eq(1)
    expect(ShoppingListItem.where(shopping_list_id: list.id)).to be_empty
  end

  it "does not delete another user's list" do
    foreign = create_user(email_address: "o@example.com").shopping_lists.create!(name: "x", from_date: day, to_date: day)
    delete shopping_list_path(foreign)
    expect(response).to have_http_status(:not_found)
    expect(ShoppingList.exists?(foreign.id)).to be(true)
  end
end

RSpec.describe "Shopping lists, review fixes", type: :request do
  let(:user) { create_user }
  let(:day) { Date.current + 1 }

  before do
    sign_in(user)
    MealPlans::AddProductEntry.call(user:, product: create_product(owner: user, name: "Rice"), grams: 200, planned_on: day, meal_type: "lunch")
    post shopping_lists_path, params: { from: day.iso8601, to: day.iso8601 }
  end

  it "rejects a bad manual quantity and a mismatched list/item pair" do
    list = user.shopping_lists.sole
    post shopping_list_items_path(list), params: { name: "Salt", quantity: "abc" }
    expect(flash[:alert]).to eq(I18n.t("shopping.errors.item_quantity_invalid"))
    expect(list.items.count).to eq(1)
    other = user.shopping_lists.create!(name: "o", from_date: day, to_date: day)
    patch shopping_list_item_path(other, list.items.first)
    expect(response).to have_http_status(:not_found)
  end

  it "sums several bought rows of a product on regenerate" do
    list = user.shopping_lists.sole
    rice = list.items.first.product
    extra = list.items.create!(product: rice, name: "Rice", quantity: 50, unit: "g", position: 9)
    [ list.items.first, extra ].each { Shopping::ToggleBought.call(user:, item_id: _1.id, bought: true) }
    post regenerate_shopping_list_path(list)
    expect(list.items.reload.where(bought: false).count).to eq(0)
  end
end

RSpec.describe "Shopping lists, really bought", type: :request do
  it "saves the amount from the item form and rejects junk" do
    user = create_user
    sign_in(user)
    day = Date.current + 1
    MealPlans::AddProductEntry.call(user:, product: create_product(owner: user, name: "Cheese"), grams: 60, planned_on: day, meal_type: "lunch")
    list = Shopping::Generate.call(user:, from: day, to: day).list
    item = list.items.first
    item.update!(bought: true)
    get shopping_list_path(list)
    expect(response.body).to include(purchased_shopping_list_item_path(list, item))
    patch purchased_shopping_list_item_path(list, item), params: { bought_quantity: "120" }
    expect(item.reload.bought_quantity).to eq(120)
    patch purchased_shopping_list_item_path(list, item), params: { bought_quantity: "abc" }
    expect(flash[:alert]).to be_present
    expect(item.reload.bought_quantity).to eq(120)
  end
end

RSpec.describe "Purchased items are tucked away", type: :request do
  it "moves ticked items with a saved amount into a collapsed section" do
    user = create_user
    sign_in(user)
    list = user.shopping_lists.create!(name: "W", from_date: Date.current, to_date: Date.current)
    a = Shopping::AddItem.call(user:, list:, name: "Cheese", quantity: 60).item
    Shopping::AddItem.call(user:, list:, name: "Bread", quantity: 1)
    patch shopping_list_item_path(list, a)
    doc = Nokogiri::HTML(get(shopping_list_path(list)) && response.body)
    expect(doc.css("[data-purchased]")).to be_empty
    a.update_columns(bought_quantity: 120)
    get shopping_list_path(list)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("details[data-purchased] [data-shopping-item]").size).to eq(1)
    expect(doc.css("[data-shopping-group] [data-shopping-item]").size).to eq(1)
  end
end

RSpec.describe "Shopping lists, pantry stays in step", type: :request do
  it "stocks on purchase, adds only the difference, takes back on untick, never duplicates" do
    user = create_user
    sign_in(user)
    rice = create_product(owner: user, name: "Rice")
    list = user.shopping_lists.create!(name: "W", from_date: Date.current, to_date: Date.current)
    item = list.items.create!(name: "Rice", product: rice, quantity: 60, unit: "g", position: 0)
    patch shopping_list_item_path(list, item)
    expect(user.pantry_items.sole.quantity).to eq(60)
    patch purchased_shopping_list_item_path(list, item, bought_quantity: "120")
    expect(user.pantry_items.sole.quantity).to eq(120)
    patch purchased_shopping_list_item_path(list, item, bought_quantity: "120", expires_on: (Date.current + 9).iso8601)
    expect(user.pantry_items.pluck(:quantity, :expires_on)).to eq([ [ 120, Date.current + 9 ] ])
    patch purchased_shopping_list_item_path(list, item, bought_quantity: "120", expires_on: (Date.current + 9).iso8601)
    expect(user.pantry_items.sole.quantity).to eq(120)
    patch shopping_list_item_path(list, item)
    expect(user.pantry_items.count).to eq(0)
    expect(list.reload.status).to eq("open")
    manual = Shopping::AddItem.call(user:, list:, name: "Salt").item
    patch shopping_list_item_path(list, manual)
    expect(user.pantry_items.count).to eq(0)
  end
end
