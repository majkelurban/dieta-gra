require "rails_helper"

RSpec.describe "Plan screen", type: :request do
  let(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }

  before { sign_in(user) }

  it "shows the day with its entries and a button to mark them eaten" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-entry-id='#{entry.id}']").text).to include("Bowl")
    expect(doc.css("form[action='#{eat_plan_entry_path(entry)}']").size).to eq(1)
  end

  it "navigates to another day and offers a way back to today" do
    get root_path(date: (today - 1).iso8601)
    expect(response.body).to include(root_path(date: today - 2))
    back = Nokogiri::HTML(response.body).css("a[href='#{root_path}']").find { _1.text.include?(I18n.t("plan.today")) }
    expect(back.at_css("svg[aria-hidden=true]")).not_to be_nil
  end

  it "does not offer eating for a future day" do
    entry = create_plan_entry(user:, recipe:, planned_on: today + 1)
    get root_path(date: (today + 1).iso8601)
    expect(Nokogiri::HTML(response.body).css("form[action='#{eat_plan_entry_path(entry)}']")).to be_empty
  end

  it "redirects an invalid date to today with a message" do
    get root_path(date: "garbage")
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq(I18n.t("flash.plan.invalid_date"))
  end

  it "marks an entry eaten and returns to its day" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    expect { post eat_plan_entry_path(entry) }.to change(FoodLogEntry, :count).by(1)
    expect(response).to redirect_to(root_path(date: entry.planned_on))
    expect(entry.reload).to be_eaten
    expect(flash[:notice]).to eq(I18n.t("flash.plan.eaten"))
  end

  it "reports what the pantry did not cover" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    PantryItem.create!(user:, product:, quantity: 50, unit: "g")
    post eat_plan_entry_path(entry)
    expect(flash[:notice]).to include(product.name)
  end

  it "does not log the same entry twice" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    post eat_plan_entry_path(entry)
    expect { post eat_plan_entry_path(entry) }.not_to change(FoodLogEntry, :count)
  end

  it "does not let one user touch another user's entry" do
    other = create_user(email_address: "other@example.com")
    entry = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "X").tap { add_ingredient(recipe: _1, product: create_product(owner: other)) })
    post eat_plan_entry_path(entry)
    expect(response).to have_http_status(:not_found)
    expect(entry.reload).not_to be_eaten
  end

  it "requires signing in" do
    delete session_path
    post eat_plan_entry_path(SecureRandom.uuid)
    expect(response).to redirect_to(new_session_path)
  end

  it "undoes an eaten entry from the screen" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    post eat_plan_entry_path(entry)
    get root_path
    expect(Nokogiri::HTML(response.body).css("form[action='#{uneat_plan_entry_path(entry)}']").size).to eq(1)
    expect { post uneat_plan_entry_path(entry) }.to change(FoodLogEntry, :count).by(-1)
    expect(response).to redirect_to(root_path(date: entry.planned_on))
    expect(flash[:notice]).to eq(I18n.t("flash.plan.uneaten"))
    expect(entry.reload).not_to be_eaten
  end

  it "refuses to undo an entry that is not eaten" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    post uneat_plan_entry_path(entry)
    expect(flash[:alert]).to eq(I18n.t("flash.plan.uneat_failed"))
  end

  it "shows kcal and all macros of an entry as separate numbers" do
    create_plan_entry(user:, recipe:, target_kcal: 400)
    get root_path
    row = Nokogiri::HTML(response.body).at_css("[data-entry-id] dl")
    expect(row.css("dd").size).to eq(4)
    expect(row.css("dt").map { _1.text.strip }).to eq([ I18n.t("plan.kcal"), *%w[protein fat carbs].map { I18n.t("plan.#{_1}_short") } ])
  end

  it "shows kcal once in the summary (above the bar), not in its macro row" do
    get root_path
    summary = Nokogiri::HTML(response.body).at_css("section[aria-label='#{I18n.t("plan.summary")}']")
    expect(summary.css("dl dd").size).to eq(3)
  end

  it "does not offer eating for an entry that cannot be calculated" do
    empty = create_recipe(author: user, name: "Empty")
    entry = create_plan_entry(user:, recipe: empty)
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("form[action='#{eat_plan_entry_path(entry)}']")).to be_empty
    expect(response.body).to include(I18n.t("plan.cannot_calculate"))
  end

  it "stays quiet on a double tap (already eaten) instead of showing an error" do
    entry = create_plan_entry(user:, recipe:, target_kcal: 400)
    post eat_plan_entry_path(entry)
    post eat_plan_entry_path(entry)
    expect(flash[:alert]).to be_nil
  end

  it "shows an error when eating a future entry is refused" do
    entry = create_plan_entry(user:, recipe:, planned_on: today + 1)
    expect { post eat_plan_entry_path(entry) }.not_to change(FoodLogEntry, :count)
    expect(flash[:alert]).to eq(I18n.t("flash.plan.eat_failed"))
  end

  it "rejects dates outside the viewable range and array params" do
    [ "99999-01-01", "1999-12-31", (today + 400).iso8601 ].each do |bad|
      get root_path(date: bad)
      expect(response).to redirect_to(root_path)
    end
    get root_path, params: { date: [ "x" ] }
    expect(response).to redirect_to(root_path)
  end

  describe "overdue meals" do
    let!(:old) { create_plan_entry(user:, recipe:, planned_on: today - 2, target_kcal: 400) }

    it "shows a banner with the overdue entry on any day" do
      [ root_path, root_path(date: (today + 1).iso8601) ].each do |path|
        get path
        doc = Nokogiri::HTML(response.body)
        expect(doc.css("[data-overdue-id='#{old.id}']").size).to eq(1)
      end
    end

    it "shows a bar on top that opens the overdue list in a modal" do
      get root_path
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("[data-overdue-open]").text).to include(I18n.t("plan.overdue.bar", count: 1))
      dialog = doc.at_css("dialog[aria-labelledby=overdue-title]")
      expect(dialog.css("[data-overdue-id='#{old.id}']").size).to eq(1)
      expect(dialog.at_css("button[data-action='modal#close']")["aria-label"]).to eq(I18n.t("plan.overdue.close"))
    end

    it "shows no banner when nothing is overdue" do
      old.destroy
      get root_path
      expect(response.body).not_to include("data-overdue")
    end

    it "eats an overdue entry on its own day and returns to the day being viewed" do
      expect { post eat_plan_entry_path(old, back: today.iso8601) }.to change(FoodLogEntry, :count).by(1)
      expect(FoodLogEntry.last.eaten_on).to eq(today - 2)
      expect(response).to redirect_to(root_path(date: today))
      expect(old.reload).to be_eaten
    end

    it "removes an overdue entry" do
      expect { delete remove_plan_entry_path(old, back: today.iso8601) }.to change(MealPlanEntry, :count).by(-1)
      expect(response).to redirect_to(root_path(date: today))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq(I18n.t("flash.plan.removed"))
    end

    it "refuses to remove an eaten entry" do
      post eat_plan_entry_path(old)
      expect { delete remove_plan_entry_path(old) }.not_to change(MealPlanEntry, :count)
      expect(flash[:alert]).to eq(I18n.t("flash.plan.remove_eaten"))
    end

    it "does not let one user remove another user's entry" do
      other = create_user(email_address: "other@example.com")
      foreign = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "X"), planned_on: today - 1)
      delete remove_plan_entry_path(foreign)
      expect(response).to have_http_status(:not_found)
      expect(MealPlanEntry.exists?(foreign.id)).to be(true)
    end

    it "ignores a garbage back param" do
      post eat_plan_entry_path(old, back: "nope")
      expect(response).to redirect_to(root_path(date: old.planned_on))
    end

    it "hides the banner on past days, where the entries are in the day's own list" do
      get root_path(date: (today - 2).iso8601)
      expect(response.body).not_to include("data-overdue")
    end

    it "labels the buttons themselves and asks before removing" do
      get root_path
      doc = Nokogiri::HTML(response.body)
      remove = doc.at_css("[data-overdue-id='#{old.id}'] form[action^='#{remove_plan_entry_path(old)}']")
      expect(remove.at_css("button")["aria-label"]).to include("Bowl")
      expect(remove["data-turbo-confirm"]).to eq(I18n.t("plan.overdue.remove_confirm"))
    end

    it "returns 404 for foreign entries on eat and uneat, and for ids that do not exist" do
      other = create_user(email_address: "other@example.com")
      foreign = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "X"), planned_on: today - 1)
      post eat_plan_entry_path(foreign)
      expect(response).to have_http_status(:not_found)
      post uneat_plan_entry_path(foreign)
      expect(response).to have_http_status(:not_found)
      delete remove_plan_entry_path(SecureRandom.uuid)
      expect(response).to have_http_status(:not_found)
    end

    it "never redirects anywhere but a date on the plan, whatever `back` says" do
      [ "//evil.com", "https://evil.com", "2026-13-45" ].each do |bad|
        post uneat_plan_entry_path(old, back: bad)
        expect(response).to redirect_to(root_path(date: old.planned_on))
      end
      post uneat_plan_entry_path(old, back: [ "x" ])
      expect(response).to redirect_to(root_path(date: old.planned_on))
    end

    it "honours `back` when undoing" do
      post eat_plan_entry_path(old)
      post uneat_plan_entry_path(old, back: today.iso8601)
      expect(response).to redirect_to(root_path(date: today))
    end

    it "requires signing in to remove" do
      delete session_path
      delete remove_plan_entry_path(old)
      expect(response).to redirect_to(new_session_path)
    end
  end
end

RSpec.describe "Week bar on the plan", type: :request do
  let(:user) { create_user }

  before { sign_in(user) }

  it "shows 7 day links, the viewed day marked as current" do
    get root_path(date: "2026-11-11")
    nav = Nokogiri::HTML(response.body).css("[role=group][aria-label=#{I18n.t('plan.week.label')}] a")
    expect(nav.size).to eq(7)
    expect(nav.map { _1["href"] }.first).to include("2026-11-09")
    expect(nav.select { _1["aria-current"] == "date" }.size).to eq(1)
  end
end

RSpec.describe "Most used products", type: :request do
  let(:user) { create_user }

  it "shows the section only when a product was used twice" do
    sign_in(user)
    product = create_product(owner: user, name: "Skyr")
    get new_product_log_path(date: Date.current.iso8601, meal_type: "snack")
    expect(Nokogiri::HTML(response.body).css("[data-frequent]")).to be_empty
    2.times { FoodLog::LogProduct.call(user:, product:, grams: 100, meal_type: "snack") }
    get new_product_log_path(date: Date.current.iso8601, meal_type: "snack")
    expect(Nokogiri::HTML(response.body).css("[data-frequent]").text).to include("Skyr")
  end
end

RSpec.describe "Leaving an ingredient out", type: :request do
  let(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice", kcal_100g: 100) }
  let(:onion) { create_product(owner: user, name: "Onion", kcal_100g: 40) }
  let(:recipe) do
    create_recipe(author: user, name: "Salad", meal_type: "lunch").tap do |r|
      add_ingredient(recipe: r, product: rice, grams: 200)
      add_ingredient(recipe: r, product: onion, grams: 50)
    end
  end
  let!(:entry) { create_plan_entry(user:, recipe:, planned_on: Date.current + 1, meal_type: "lunch") }

  before { sign_in(user) }

  it "multiplies the ingredient amounts by the chosen number of portions and lists each ingredient once" do
    get plan_entry_path(entry)
    one = Nokogiri::HTML(response.body)
    expect(one.css("[data-ingredient-edit] li").size).to eq(2)
    expect(one.text).to include("200 g")
    get plan_entry_path(entry, portions: 3)
    three = Nokogiri::HTML(response.body)
    expect(three.css("[data-ingredient-edit] li").size).to eq(2)
    expect(three.text).to include("600 g", "150 g")
    expect(three.text.scan("Rice").size).to eq(1)
  end

  it "keeps the chosen portions after removing an ingredient and refuses absurd values" do
    onion_id = recipe.ingredients.find { _1.product_id == onion.id }.id
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: onion_id, portions: "4" }
    expect(response).to redirect_to(plan_entry_path(entry, portions: "4"))
    get plan_entry_path(entry, portions: 9999)
    expect(response.body).to include("6000 g")
    get plan_entry_path(entry, portions: "abc")
    expect(response).to have_http_status(:ok)
  end

  it "shows named buttons, removes an ingredient and offers to put it back" do
    get plan_entry_path(entry)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-ingredient-edit] button").size).to eq(2)
    onion_id = recipe.ingredients.find { _1.product_id == onion.id }.id
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: onion_id }
    expect(response).to have_http_status(:see_other)
    get plan_entry_path(entry)
    expect(response.body).to include("line-through")
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: onion_id, restore: "1" }
    get plan_entry_path(entry)
    expect(response.body).not_to include("line-through")
  end

  it "refuses the last ingredient with a message and another user's entry" do
    ids = recipe.ingredients.map(&:id)
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: ids.first }
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: ids.last }
    expect(flash[:alert]).to eq(I18n.t("flash.plan.ingredient_last"))
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: [ "x" ] }
    expect(flash[:alert]).to eq(I18n.t("flash.plan.ingredient_failed"))
    sign_in(create_user(email_address: "o@example.com"))
    patch ingredient_plan_entry_path(entry), params: { ingredient_id: ids.first }
    expect(response).to have_http_status(:not_found)
  end
end

RSpec.describe "Copy another day", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, name: "Skyr", kcal_100g: 60) }

  before { sign_in(user) }

  it "lists tiles of the last 2 weeks with meals and macros, newest first, and copies the picked one" do
    MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: "2026-11-05", meal_type: "snack")
    MealPlans::AddProductEntry.call(user:, product:, grams: 200, planned_on: "2026-11-10", meal_type: "lunch")
    MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: "2026-10-01", meal_type: "lunch")
    get root_path(date: "2026-11-13")
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-copy-open]").size).to eq(1)
    tiles = doc.css("[data-copy-date]")
    expect(tiles.map { _1["data-copy-date"] }).to eq(%w[2026-11-10 2026-11-05])
    expect(tiles.first.text).to include("Skyr")
    expect(doc.css("form[action*=day_copies]").size).to eq(2)
    post day_copies_path, params: { date: "2026-11-13", from: "2026-11-10" }
    expect(MealPlanEntry.where(user:, planned_on: Date.new(2026, 11, 13)).count).to eq(1)
  end

  it "shows the empty note, wraps meals in a collapsible Food section, and refuses a bad source date" do
    get root_path(date: "2026-11-13")
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-copy-empty]")).not_to be_empty
    expect(doc.css("details[data-food-section] details[data-slot]").size).to eq(4)
    post day_copies_path, params: { date: "2026-11-13", from: "nope" }
    expect(flash[:alert]).to eq(I18n.t("flash.plan.invalid_date"))
  end
end

RSpec.describe "Staying on the same plan URL", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user) }

  before { sign_in(user) }

  it "redirects back to the exact plan URL it came from (so Turbo can morph), and ignores foreign referers" do
    day = Date.current - 1
    entry = MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: day, meal_type: "snack").entry
    post eat_plan_entry_path(entry), headers: { "Referer" => "http://www.example.com/" }
    expect(response).to redirect_to("/")
    post uneat_plan_entry_path(entry), headers: { "Referer" => "http://www.example.com/?date=#{day.iso8601}" }
    expect(response).to redirect_to("/?date=#{day.iso8601}")
    post eat_plan_entry_path(entry), headers: { "Referer" => "http://evil.test/" }
    expect(response).to redirect_to(root_path(date: day))
  end
end

RSpec.describe "Expiring bar hiding and food summary", type: :request do
  it "hides the expiring bar for the day and shows eaten counts on the food header" do
    user = create_user
    sign_in(user)
    Pantry::AddItem.call(user:, product: create_product(owner: user, name: "Milk"), grams: 500, expires_on: Date.current + 1)
    get root_path
    expect(Nokogiri::HTML(response.body).css("[data-expiring-open]")).not_to be_empty
    post expiring_dismissal_path
    get root_path
    expect(Nokogiri::HTML(response.body).css("[data-expiring-open]")).to be_empty
    pantry_link = get(pantry_items_path)
    expect(response.body).to include("Milk")
    expect(pantry_link).to eq(200)
  end

  it "shows the eaten summary in the collapsed food header" do
    user = create_user
    sign_in(user)
    recipe = create_recipe(author: user, name: "Soup", meal_type: "lunch")
    add_ingredient(recipe:, product: create_product(owner: user, name: "Pea"), grams: 100)
    create_plan_entry(user:, recipe:, planned_on: Date.current, meal_type: "lunch")
    get root_path
    expect(Nokogiri::HTML(response.body).at_css("[data-food-progress]").text).to include("zjedzone 0 z 1")
  end
end


RSpec.describe "Folding meals and eating a whole meal at once", type: :request do
  let(:user) { create_user }
  let(:rice) { create_product(owner: user, name: "Rice", kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product: rice, grams: 200) } }
  let(:today) { FoodLog::Entries.today_for(user) }
  let!(:first) { create_plan_entry(user:, recipe:, planned_on: today, meal_type: "lunch", target_kcal: 300) }
  let!(:second) { create_plan_entry(user:, recipe:, planned_on: today, meal_type: "lunch", target_kcal: 300) }

  before { sign_in(user) }

  it "keeps a slot with something left open, offers one button for all of it, and folds the slot once everything is eaten" do
    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("details[data-slot=lunch]")["open"]).not_to be_nil
    expect(doc.css("form[action='#{eat_all_plan_entries_path(date: today.iso8601, meal_type: "lunch")}']").size).to eq(1)

    post eat_all_plan_entries_path(date: today.iso8601, meal_type: "lunch")
    expect(response).to have_http_status(:see_other)
    expect([ first, second ].map { _1.reload.eaten? }).to eq([ true, true ])

    get root_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("details[data-slot=lunch]")["open"]).to be_nil
    expect(doc.at_css("details[data-slot=lunch] [data-slot-summary]").text).to include("2/2")
    expect(doc.css("[data-eat-all=lunch]")).to be_empty
  end

  it "does not log the same meal twice, skips other slots, and refuses future days and junk" do
    post eat_all_plan_entries_path(date: today.iso8601, meal_type: "lunch")
    post eat_all_plan_entries_path(date: today.iso8601, meal_type: "lunch")
    expect(FoodLogEntry.where(user:).count).to eq(2)
    dinner = create_plan_entry(user:, recipe:, planned_on: today, meal_type: "dinner", target_kcal: 300)
    post eat_all_plan_entries_path(date: today.iso8601, meal_type: "lunch")
    expect(dinner.reload.eaten?).to be(false)
    post eat_all_plan_entries_path(date: (today + 1).iso8601, meal_type: "lunch")
    expect(flash[:alert]).to be_present
    post eat_all_plan_entries_path(date: "nope", meal_type: "lunch")
    expect(flash[:alert]).to be_present
    post eat_all_plan_entries_path(date: today.iso8601, meal_type: "brunch")
    expect(flash[:alert]).to be_present
  end
end
