require "rails_helper"

RSpec.describe "Expiring bar on the plan", type: :request do
  let(:user) { create_user }
  let(:milk) { create_product(owner: user, name: "Milk") }

  before { sign_in(user) }

  it "shows nothing when nothing expires, then a bar with recipe ideas" do
    get root_path
    expect(Nokogiri::HTML(response.body).css("[data-expiring-open]")).to be_empty
    Pantry::AddItem.call(user:, product: milk, grams: 500, expires_on: Date.current + 1)
    recipe = create_recipe(author: user, name: "Porridge", meal_type: "breakfast")
    add_ingredient(recipe:, product: milk, grams: 200)
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-expiring-open]")).not_to be_empty
    expect(doc.at_css("[data-expiring]").text).to include("Milk", "Porridge")
  end

  it "adds to the newest open list, or says there is none, and refuses foreign rows" do
    item = Pantry::AddItem.call(user:, product: milk, grams: 500, expires_on: Date.current + 1).item
    post shop_pantry_item_path(item)
    expect(flash[:alert]).to be_present
    list = user.shopping_lists.create!(name: "L", from_date: Date.current, to_date: Date.current)
    post shop_pantry_item_path(item)
    expect(list.items.sole.name).to eq("Milk")
    other = create_user(email_address: "o@example.com")
    foreign = Pantry::AddItem.call(user: other, product: create_product(owner: other, name: "Oats"), grams: 10).item
    post shop_pantry_item_path(foreign)
    expect(response).to have_http_status(:not_found)
  end
end

RSpec.describe "Expiring bar, list choice", type: :request do
  it "offers the newest open lists and a new-list link, and adds to the chosen one" do
    user = create_user
    sign_in(user)
    item = Pantry::AddItem.call(user:, product: create_product(owner: user, name: "Milk"), grams: 500, expires_on: Date.current + 1).item
    old = user.shopping_lists.create!(name: "Old", from_date: Date.current, to_date: Date.current, created_at: 2.days.ago)
    4.times { |i| user.shopping_lists.create!(name: "L#{i}", from_date: Date.current, to_date: Date.current) }
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-shop-lists] form").size).to eq(3)
    expect(doc.css("[data-new-list-link]")).not_to be_empty
    post shop_pantry_item_path(item, list_id: old.id)
    expect(old.items.sole.name).to eq("Milk")
    post shop_pantry_item_path(item, list_id: create_user(email_address: "o@example.com").shopping_lists.create!(name: "x", from_date: Date.current, to_date: Date.current).id)
    expect(response).to have_http_status(:not_found)
  end
end
