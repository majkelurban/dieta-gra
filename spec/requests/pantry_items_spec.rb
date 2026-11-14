require "rails_helper"

RSpec.describe "Pantry screen", type: :request do
  let(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice", kcal_100g: 100) }

  before { sign_in(user) }

  it "is linked from the profile and empty at first" do
    get profile_path
    expect(response.body).to include(pantry_items_path)
    get pantry_items_path
    expect(Nokogiri::HTML(response.body).css("[data-pantry-empty]")).not_to be_empty
  end

  it "adds a product with an amount and expiry, then steps the amount and removes it" do
    post pantry_items_path, params: { product_id: rice.id, amount: "250", expires_on: (Date.current + 2).iso8601 }
    expect(response).to redirect_to(pantry_items_path)
    item = user.pantry_items.first
    expect(item.quantity).to eq(250)
    get pantry_items_path
    row = Nokogiri::HTML(response.body).at_css("[data-pantry-id='#{item.id}']")
    expect(row["data-status"]).to eq("soon")
    patch pantry_item_path(item, direction: "up")
    expect(item.reload.quantity).to eq(350)
    patch pantry_item_path(item, direction: "down")
    patch pantry_item_path(item, direction: "down")
    patch pantry_item_path(item, direction: "down")
    patch pantry_item_path(item, direction: "down")
    expect(item.reload.quantity).to eq(0)
    delete pantry_item_path(item)
    expect(user.pantry_items.count).to eq(0)
  end

  it "marks expired rows and shows what the plan reserves" do
    Pantry::AddItem.call(user:, product: create_product(owner: user, name: "Old milk"), grams: 500, expires_on: Date.current - 1)
    Pantry::AddItem.call(user:, product: rice, grams: 500, expires_on: Date.current + 10)
    recipe = create_recipe(author: user, name: "Pilaf", meal_type: "lunch").tap { add_ingredient(recipe: _1, product: rice, grams: 100) }
    create_plan_entry(user:, recipe:, planned_on: Date.current + 1, meal_type: "lunch")
    Pantry::Allocate.call(user:, from: Date.current + 1, to: Date.current + 1)
    get pantry_items_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("[data-status=expired]")).not_to be_nil
    expect(doc.at_css("[data-reserved]").text).to include("Pilaf")
  end

  it "refuses bad input and other users' rows" do
    post pantry_items_path, params: { product_id: rice.id, amount: "abc" }
    expect(response).to have_http_status(:unprocessable_content)
    post pantry_items_path, params: { product_id: rice.id, amount: "10", expires_on: "nope" }
    expect(response).to have_http_status(:unprocessable_content)
    post pantry_items_path, params: { product_id: [ "x" ], amount: "10" }
    expect(response).to have_http_status(:not_found)
    other = create_user(email_address: "o@example.com")
    foreign = Pantry::AddItem.call(user: other, product: create_product(owner: other, name: "Oats"), grams: 100).item
    patch pantry_item_path(foreign, direction: "up")
    expect(response).to have_http_status(:not_found)
    delete pantry_item_path(foreign)
    expect(response).to have_http_status(:not_found)
  end

  it "searches products when adding" do
    rice
    get new_pantry_item_path(q: "ric")
    expect(Nokogiri::HTML(response.body).css("[data-pantry-products] li").size).to eq(1)
  end
end

RSpec.describe "Pantry screen, details", type: :request do
  let(:user) { create_user }

  before { sign_in(user) }

  it "refuses a missing or unknown direction and steps pieces by one" do
    egg = create_product(owner: user, name: "Egg", counted_in_pieces: true, grams_per_piece: 60)
    item = Pantry::AddItem.call(user:, product: egg, pieces: 3).item
    patch pantry_item_path(item)
    expect(response).to have_http_status(:unprocessable_content)
    patch pantry_item_path(item, direction: "sideways")
    expect(response).to have_http_status(:unprocessable_content)
    expect(item.reload.quantity).to eq(3)
    patch pantry_item_path(item, direction: "up")
    expect(item.reload.quantity).to eq(4)
  end

  it "flags a row whose stock fell below what the plan reserves" do
    rice = create_product(owner: user, name: "Rice", kcal_100g: 100)
    item = Pantry::AddItem.call(user:, product: rice, grams: 300).item
    recipe = create_recipe(author: user, name: "Pilaf", meal_type: "lunch").tap { add_ingredient(recipe: _1, product: rice, grams: 250) }
    create_plan_entry(user:, recipe:, planned_on: Date.current + 1, meal_type: "lunch")
    Pantry::Allocate.call(user:, from: Date.current + 1, to: Date.current + 1)
    patch pantry_item_path(item, direction: "down")
    patch pantry_item_path(item, direction: "down")
    get pantry_items_path
    expect(Nokogiri::HTML(response.body).css("[data-over-reserved]")).not_to be_empty
  end
end

RSpec.describe "Pantry filters", type: :request do
  it "filters by search and category and shows compact rows" do
    user = create_user
    sign_in(user)
    milk = create_product(owner: user, name: "Milk")
    rice = create_product(owner: user, name: "Rice")
    [ milk, rice ].each { Pantry::AddItem.call(user:, product: _1, grams: 100) }
    get pantry_items_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-pantry-list] > li").size).to eq(2)
    expect(doc.css("[data-pantry-list] details")).not_to be_empty
    get pantry_items_path(q: "mil")
    expect(Nokogiri::HTML(response.body).css("[data-pantry-list] > li").size).to eq(1)
    get pantry_items_path(q: "zzz")
    expect(Nokogiri::HTML(response.body).css("[data-pantry-no-match]")).not_to be_empty
    get pantry_items_path(category: milk.category_id)
    expect(response).to have_http_status(:ok)
    get new_pantry_item_path(product_id: milk.id)
    expect(response.body).to include("expires_hint")
  end
end

RSpec.describe "Pantry add, back link", type: :request do
  it "goes back to the product picker from the amount step, keeping the search" do
    user = create_user
    sign_in(user)
    milk = create_product(owner: user, name: "Milk")
    get new_pantry_item_path(product_id: milk.id, q: "mil")
    expect(Nokogiri::HTML(response.body).at_css("a[data-back-link]")["href"]).to eq(new_pantry_item_path(q: "mil"))
    get new_pantry_item_path
    expect(Nokogiri::HTML(response.body).at_css("a[data-back-link]")["href"]).to eq(pantry_items_path)
  end
end
