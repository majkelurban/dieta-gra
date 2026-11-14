require "rails_helper"

RSpec.describe "Pantry batches by expiry date" do
  let!(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice", kcal_100g: 100) }
  let(:day) { Date.current + 1 }

  def stock(grams, expires_on) = Pantry::AddItem.call(user:, product: rice, grams:, expires_on:).item

  def plan(grams)
    recipe = create_recipe(author: user, name: "Pilaf #{grams}", meal_type: "lunch")
    add_ingredient(recipe:, product: rice, grams:)
    create_plan_entry(user:, recipe:, planned_on: day, meal_type: "lunch")
  end

  it "reserves from the soonest batch first and spills over to the next" do
    sooner = stock(30, Date.current + 5)
    later = stock(100, Date.current + 20)
    entry = plan(60)
    result = Pantry::Allocate.call(user:, from: day, to: day)
    expect(result.shortages).to be_empty
    held = PantryAllocation.where(meal_plan_entry: entry).to_h { [ _1.pantry_item_id, _1.quantity ] }
    expect(held).to eq(sooner.id => 30, later.id => 30)
  end

  it "does not use a batch that expires before the meal and reports the shortage" do
    stock(500, Date.current)
    stock(10, Date.current + 20)
    plan(60)
    shortage = Pantry::Allocate.call(user:, from: day, to: day).shortages.sole
    expect([ shortage.reason, shortage.missing ]).to eq([ :short, 50 ])
  end

  it "takes eaten stock from the soonest batch first" do
    sooner = stock(30, Date.current + 5)
    later = stock(100, Date.current + 20)
    Pantry::Consume.call(user:, entry: plan(60))
    expect([ sooner.reload.quantity, later.reload.quantity ]).to eq([ 0, 70 ])
  end

  it "shows one row per product with the total, and a row per date after expanding" do
    sign_in_user = user
    stock(5, Date.current + 14)
    stock(2, Date.current + 28)
    stock(3, Date.current + 28)
    expect(user.pantry_items.where(product: rice).pluck(:quantity)).to contain_exactly(5, 5)
    expect(Pantry::Overview.call(user: sign_in_user).rows.size).to eq(2)
  end

  it "counts all batches as stock when making a shopping list" do
    stock(100, Date.current + 5)
    stock(100, nil)
    MealPlans::AddProductEntry.call(user:, product: rice, grams: 150, planned_on: day, meal_type: "lunch")
    expect(Shopping::Generate.call(user:, from: day, to: day).error).to eq(:nothing_to_buy)
  end
end

RSpec.describe "Pantry screen with batches", type: :request do
  it "shows the total on the row and each date inside" do
    user = create_user
    sign_in(user)
    apple = create_product(owner: user, name: "Apple", counted_in_pieces: true, grams_per_piece: 150)
    Pantry::AddItem.call(user:, product: apple, pieces: 5, expires_on: Date.current + 1)
    Pantry::AddItem.call(user:, product: apple, pieces: 2, expires_on: Date.current + 14)
    get pantry_items_path
    doc = Nokogiri::HTML(response.body)
    product_row = doc.css("[data-pantry-product]").sole
    expect(product_row.at_css("summary").text).to include("7")
    expect(product_row.css("[data-batch-date]").size).to eq(2)
  end
end
