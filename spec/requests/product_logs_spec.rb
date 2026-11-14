require "rails_helper"

RSpec.describe "Logging products", type: :request do
  let(:user) { create_user }
  let(:today) { user_today(user) }
  let!(:banana) { create_product(owner: nil, name: "Banana", kcal_100g: 90) }

  before { sign_in(user) }

  it "has an Add product button on every slot of today and of future days" do
    get plan_path
    expect(Nokogiri::HTML(response.body).css("a[href^='#{new_product_log_path}']").size).to eq(4)
    get plan_path(date: (today + 1).iso8601)
    expect(Nokogiri::HTML(response.body).css("a[href^='#{new_product_log_path}']").size).to eq(4)
  end

  describe "picking a product" do
    it "lists, searches, and shows recently used products on top" do
      create_product(owner: nil, name: "Cheese")
      FoodLog::LogProduct.call(user:, product: banana, grams: BigDecimal("100"), meal_type: "snack")
      get new_product_log_path(meal_type: "snack")
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-recent] li").map(&:text).join).to include("Banana")
      expect(doc.css("[data-results] li").size).to eq(2)
      get new_product_log_path(meal_type: "snack", q: "chee")
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-recent]")).to be_empty
      expect(doc.css("[data-results] li").map(&:text).join).to include("Cheese")
    end

    it "hides other people's products, and 404s on them" do
      secret = create_product(owner: create_user(email_address: "o@example.com"), name: "Secret")
      get new_product_log_path(meal_type: "snack")
      expect(response.body).not_to include("Secret")
      get new_product_log_path(meal_type: "snack", product_id: secret.id)
      expect(response).to have_http_status(:not_found)
    end

    it "404s on a bad meal type, bad date, and a date beyond the plannable range" do
      get new_product_log_path(meal_type: "brunch")
      expect(response).to have_http_status(:not_found)
      get new_product_log_path(meal_type: "snack", date: "nope")
      expect(response).to have_http_status(:not_found)
      get new_product_log_path(meal_type: "snack", date: (today + 400).iso8601)
      expect(response).to have_http_status(:not_found)
    end

    it "offers a future day with plan wording" do
      get new_product_log_path(product_id: banana.id, meal_type: "snack", date: (today + 1).iso8601)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("product_logs.submit_plan"), I18n.t("product_logs.amount_plan"))
    end

    it "shows portions with their numbers for the chosen product" do
      get new_product_log_path(meal_type: "snack", product_id: banana.id)
      expect(response.body).to include("100 g", "200 g")
      expect(Nokogiri::HTML(response.body).css("input[name=grams]").size).to eq(4)
    end
  end

  describe "saving" do
    def save(**params) = post(product_logs_path, params: { product_id: banana.id, meal_type: "snack" }.merge(params))

    it "plans the chosen portion for today (not eaten) and shows it in the plan" do
      expect { save(grams: "150") }.to change(MealPlanEntry, :count).by(1)
      expect(FoodLogEntry.count).to eq(0)
      expect(response).to redirect_to(plan_path(date: today))
      entry = MealPlanEntry.last
      expect(entry).to have_attributes(grams: 150, meal_type: "snack", planned_on: today, product_id: banana.id)
      expect(entry.food_log_entry_id).to be_nil
      get plan_path
      expect(response.body).to include(remove_plan_entry_path(entry))
    end

    it "lets a typed amount win over a tile, accepting a comma" do
      save(grams: "100", custom_grams: "37,5")
      expect(MealPlanEntry.last.grams).to eq(BigDecimal("37.5"))
    end

    it "plans on a past day too" do
      save(grams: "100", date: (today - 2).iso8601)
      expect(MealPlanEntry.last.planned_on).to eq(today - 2)
    end

    it "refuses bad amounts without saving" do
      [ "", "0", "-5", "abc", "1e3x", "NaN", "999999" ].each do |bad|
        expect { save(grams: bad) }.not_to change(MealPlanEntry, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "plans (does not log) on a future day" do
      save(grams: "100", date: (today + 1).iso8601)
      expect(response).to redirect_to(plan_path(date: today + 1))
      expect(response).to have_http_status(:see_other)
      expect(FoodLogEntry.count).to eq(0)
      expect(MealPlanEntry.where(product_id: banana.id, planned_on: today + 1, grams: 100).count).to eq(1)
      get plan_path(date: (today + 1).iso8601)
      expect(response.body).to include(I18n.t("flash.product_logs.planned", name: "Banana"))
    end

    it "keeps the planned amount for a typed value and refuses a bad one on a future day" do
      save(grams: "100", custom_grams: "250", date: (today + 1).iso8601)
      expect(MealPlanEntry.last.grams).to eq(250)
      save(grams: "100", custom_grams: "abc", date: (today + 1).iso8601)
      expect(response).to have_http_status(:unprocessable_content)
      expect(MealPlanEntry.count).to eq(1)
    end

    it "refuses a date beyond the plannable range and somebody else's product" do
      save(grams: "100", date: (today + 400).iso8601)
      expect(response).to have_http_status(:not_found)
      secret = create_product(owner: create_user(email_address: "o@example.com"), name: "Secret")
      post product_logs_path, params: { product_id: secret.id, meal_type: "snack", grams: "100" }
      expect(response).to have_http_status(:not_found)
      expect(FoodLogEntry.count).to eq(0)
    end
  end

  describe "removing" do
    let!(:entry) { FoodLog::LogProduct.call(user:, product: banana, grams: BigDecimal("100"), meal_type: "snack").entry }

    it "deletes the entry" do
      expect { delete product_log_path(entry) }.to change(FoodLogEntry, :count).by(-1)
      expect(response).to redirect_to(plan_path(date: today))
    end

    it "does not touch an entry of the plan, nor somebody else's" do
      recipe = create_recipe(author: user, name: "R", meal_type: "lunch").tap { add_ingredient(recipe: _1, product: banana, grams: 100) }
      plan = create_plan_entry(user:, recipe:)
      MealPlans::MarkEaten.call(user:, entry: plan)
      expect { delete product_log_path(plan.reload.food_log_entry) }.not_to change(FoodLogEntry, :count)
      expect(flash[:alert]).to eq(I18n.t("flash.product_logs.linked"))
      other = create_user(email_address: "o@example.com")
      foreign = FoodLog::LogProduct.call(user: other, product: banana, grams: BigDecimal("100"), meal_type: "snack").entry
      delete product_log_path(foreign)
      expect(response).to have_http_status(:not_found)
    end

    it "counts into the day totals while it exists" do
      get plan_path
      expect(response.body).to include("90")
    end
  end
end

RSpec.describe "Creating a product while logging", type: :request do
  let(:user) { create_user }
  let!(:category) { create_category(name: "Fruit") }
  let(:valid) { { name: "Mango", category_id: category.id, kcal_100g: "60,5", protein_100g: "0.8", fat_100g: "0.4", carbs_100g: "15" } }

  before { sign_in(user) }

  it "renders the form" do
    get new_product_path(meal_type: "snack")
    expect(response.body).to include("Fruit")
  end

  it "creates a private product and goes to the amount screen" do
    expect { post products_path, params: { meal_type: "snack", product: valid } }.to change(Product, :count).by(1)
    product = Product.find_by!(name: "Mango")
    expect(product).to have_attributes(owner_user_id: user.id, kcal_100g: BigDecimal("60.5"))
    expect(response).to redirect_to(new_product_log_path(product_id: product.id, date: user_today(user).iso8601, meal_type: "snack"))
  end

  it "counts a product with a piece weight in pieces" do
    post products_path, params: { meal_type: "snack", product: valid.merge(grams_per_piece: "120") }
    expect(Product.find_by!(name: "Mango")).to have_attributes(counted_in_pieces: true, grams_per_piece: 120)
  end

  it "re-renders with errors for invalid data, a missing category, and ignores unknown fields" do
    expect { post products_path, params: { meal_type: "snack", product: valid.merge(protein_100g: "80", fat_100g: "80") } }.not_to change(Product, :count)
    expect(response).to have_http_status(:unprocessable_content)
    post products_path, params: { meal_type: "snack", product: valid.merge(category_id: "") }
    expect(response).to have_http_status(:unprocessable_content)
    post products_path, params: { meal_type: "snack", product: valid.merge(owner_user_id: SecureRandom.uuid) }
    expect(Product.find_by!(name: "Mango").owner_user_id).to eq(user.id)
  end

  it "works for a future day and 404s for a bad meal type or a date beyond the range" do
    get new_product_path(meal_type: "snack", date: (user_today(user) + 1).iso8601)
    expect(response).to have_http_status(:ok)
    get new_product_path(meal_type: "x")
    expect(response).to have_http_status(:not_found)
    get new_product_path(meal_type: "snack", date: (user_today(user) + 400).iso8601)
    expect(response).to have_http_status(:not_found)
  end
end

RSpec.describe "Malformed params", type: :request do
  let(:user) { create_user }
  let!(:banana) { create_product(owner: nil, name: "Banana") }

  before { sign_in(user) }

  it "answers 404/400 instead of 500 for array and hash ids and a scalar product" do
    get new_product_log_path(meal_type: "snack", product_id: [ banana.id ])
    expect(response).to have_http_status(:not_found)
    get "/product_logs/new?meal_type=snack&product_id[a]=b"
    expect(response).to have_http_status(:not_found)
    post products_path, params: { meal_type: "snack", product: "x" }
    expect(response).to have_http_status(:bad_request)
  end

  it "refuses grams that round to zero or use odd notation, and keeps the chosen portion on error" do
    [ "0.001", "1_0", "1e2", "5." ].each do |bad|
      post product_logs_path, params: { product_id: banana.id, meal_type: "snack", grams: bad }
      expect(response).to have_http_status(:unprocessable_content)
    end
    post product_logs_path, params: { product_id: banana.id, meal_type: "snack", grams: "150", custom_grams: "x" }
    expect(Nokogiri::HTML(response.body).at_css("input[name=grams][checked]")["value"]).to eq("150.0")
  end
end

RSpec.describe "Typed amount in pieces", type: :request do
  let(:user) { create_user }
  let!(:egg) { create_product(owner: nil, name: "Egg", kcal_100g: 143).tap { _1.update!(counted_in_pieces: true, grams_per_piece: 60) } }
  let!(:rice) { create_product(owner: nil, name: "Rice") }

  before { sign_in(user) }

  def save(product, **params) = post(product_logs_path, params: { product_id: product.id, meal_type: "snack" }.merge(params))

  it "shows the unit select only for products counted in pieces" do
    get new_product_log_path(meal_type: "snack", product_id: egg.id)
    expect(Nokogiri::HTML(response.body).css("select[name=custom_unit] option").map { _1["value"] }).to eq(%w[g pcs])
    get new_product_log_path(meal_type: "snack", product_id: rice.id)
    expect(Nokogiri::HTML(response.body).css("select[name=custom_unit]")).to be_empty
  end

  it "turns typed pieces into grams, accepting halves" do
    save(egg, grams: "100", custom_grams: "2", custom_unit: "pcs")
    expect(MealPlanEntry.last.grams).to eq(120)
    save(egg, grams: "100", custom_grams: "1,5", custom_unit: "pcs")
    expect(MealPlanEntry.last.grams).to eq(90)
  end

  it "keeps grams as grams and refuses pieces for a product without a piece weight" do
    save(egg, grams: "100", custom_grams: "2", custom_unit: "g")
    expect(MealPlanEntry.last.grams).to eq(2)
    expect { save(rice, grams: "100", custom_grams: "2", custom_unit: "pcs") }.not_to change(MealPlanEntry, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "refuses absurd piece counts" do
    expect { save(egg, custom_grams: "5000", custom_unit: "pcs") }.not_to change(MealPlanEntry, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end
end

RSpec.describe "Add menu on a slot", type: :request do
  let(:user) { create_user }
  let(:today) { user_today(user) }

  before { sign_in(user) }

  it "shows both Add meal and Add product on every slot of today and past days" do
    [ today, today - 1 ].each do |day|
      get plan_path(date: day.iso8601)
      menus = Nokogiri::HTML(response.body).css("[data-add-menu]")
      expect(menus.size).to eq(4)
      menus.each do |menu|
        hrefs = menu.css("a").map { _1["href"] }
        expect(hrefs.grep(/\A#{new_meal_addition_path}/).size).to eq(1)
        expect(hrefs.grep(/\A#{new_product_log_path}/).size).to eq(1)
      end
    end
  end

  it "shows both Add buttons on future days too" do
    get plan_path(date: (today + 1).iso8601)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-add-menu]").size).to eq(4)
    expect(doc.css("a[href^='#{new_meal_addition_path}']").size).to eq(4)
  end
end

RSpec.describe "Planning products on future days", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create_user }
  let(:today) { user_today(user) }
  let!(:banana) { create_product(owner: nil, name: "Banana", kcal_100g: 90) }

  before { sign_in(user) }

  def save(**params) = post(product_logs_path, params: { product_id: banana.id, meal_type: "snack", grams: "100" }.merge(params))

  it "accepts the range edges: today + 366 yes, today + 367 no" do
    save(date: (today + 366).iso8601)
    expect(response).to have_http_status(:see_other)
    save(date: (today + 367).iso8601)
    expect(response).to have_http_status(:not_found)
  end

  it "re-renders a bad future amount with plan wording" do
    save(date: (today + 1).iso8601, grams: "abc")
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include(I18n.t("product_logs.submit_plan"))
  end

  it "plans on the user's local today, not UTC" do
    user.update!(time_zone: "Pacific/Auckland")
    travel_to Time.utc(2026, 11, 13, 20, 0) do # already 14 Nov 09:00 in Auckland
      local = user_today(user)
      expect(local).to eq(Date.new(2026, 11, 14))
      save(date: local.iso8601)
      expect(MealPlanEntry.where(planned_on: local).count).to eq(1)
      expect(FoodLogEntry.count).to eq(0)
      save(date: (local + 1).iso8601)
      expect(MealPlanEntry.where(planned_on: local + 1).count).to eq(1)
    end
  end

  it "plans a product, then removes it from the planned card" do
    day = today + 2
    save(date: day.iso8601)
    entry = MealPlanEntry.find_by!(product_id: banana.id, planned_on: day)
    get plan_path(date: day.iso8601)
    expect(response.body).to include(remove_plan_entry_path(entry))
    delete remove_plan_entry_path(entry, back: day.iso8601)
    expect(response).to have_http_status(:see_other)
    expect(MealPlanEntry.exists?(entry.id)).to be(false)
  end

  it "goes from a new private product on a future day to a plan entry" do
    category = create_category(name: "Fruit")
    day = (today + 1).iso8601
    post products_path, params: { meal_type: "snack", date: day, product: { name: "Mango", category_id: category.id, kcal_100g: "60", protein_100g: "1", fat_100g: "0.4", carbs_100g: "15" } }
    expect(response).to have_http_status(:see_other)
    expect(response.location).to include(new_product_log_path, "date=#{day}")
    mango = Product.find_by!(name: "Mango")
    post product_logs_path, params: { product_id: mango.id, meal_type: "snack", date: day, grams: "120" }
    expect(MealPlanEntry.where(product_id: mango.id, grams: 120).count).to eq(1)
    expect(FoodLogEntry.count).to eq(0)
  end
end
