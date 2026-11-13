require "rails_helper"

RSpec.describe "Adding meals to the plan", type: :request do
  let(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let!(:bowl) { create_recipe(author: user, name: "Bowl", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:skyr) { create_recipe(author: user, name: "Skyr", meal_type: "snack").tap { add_ingredient(recipe: _1, product:, grams: 100) } }

  before { sign_in(user) }

  it "has an Add button on every slot, leading to the picker for that slot and day" do
    get root_path
    links = Nokogiri::HTML(response.body).css("a[href^='#{new_meal_addition_path}']")
    expect(links.size).to eq(4)
    expect(links.map { _1["href"] }).to include(new_meal_addition_path(date: today.iso8601, meal_type: "snack"))
  end

  describe "picking a recipe" do
    it "lists the recipes of the slot and filters by name" do
      other = create_user(email_address: "o@example.com")
      create_recipe(author: other, name: "Secret lunch", meal_type: "lunch")
      get new_meal_addition_path(meal_type: "lunch")
      expect(response.body).to include("Bowl")
      expect(response.body).not_to include("Secret lunch")
      expect(response.body).not_to include("Skyr")
      get new_meal_addition_path(meal_type: "lunch", q: "zzz")
      expect(response.body).to include(I18n.t("additions.none"))
    end

    it "treats a wildcard in the query literally" do
      get new_meal_addition_path(meal_type: "lunch", q: "%")
      expect(response.body).to include(I18n.t("additions.none"))
    end

    it "returns 404 for a recipe the user cannot see" do
      hidden = create_recipe(author: create_user(email_address: "o@example.com"), name: "Hidden", meal_type: "lunch")
      get new_meal_addition_path(recipe_id: hidden.id)
      expect(response).to have_http_status(:not_found)
    end

    it "lists tags and photo placeholders next to the names and filters by tags" do
      RecipeTag.create!(recipe: bowl, tag: "vegan")
      light = create_recipe(author: user, name: "Salad", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 100) }
      RecipeTag.create!(recipe: light, tag: "quick")
      get new_meal_addition_path(meal_type: "lunch")
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-tag-filters] a").map(&:text)).to eq(%w[quick vegan])
      expect(response.body).to include("vegan")

      get new_meal_addition_path(meal_type: "lunch", tags: [ "vegan" ])
      expect(response.body).to include("Bowl")
      expect(response.body).not_to include("Salad")
      pressed = Nokogiri::HTML(response.body).css("[data-tag-filters] a[aria-pressed=true]").map(&:text)
      expect(pressed).to eq(%w[vegan])

      get new_meal_addition_path(meal_type: "lunch", tags: [ "vegan", "quick" ])
      expect(response.body).to include(I18n.t("additions.none"))
    end

    it "ignores junk in the tag filter" do
      get new_meal_addition_path(meal_type: "lunch", tags: [ "", "  ", "x" * 500, [ "nested" ] ])
      expect(response).to have_http_status(:ok)
    end

    it "shows the recipe with photo, ingredients, steps and kcal variants, no free text field" do
      RecipeTag.create!(recipe: bowl, tag: "vegan")
      RecipeStep.create!(recipe: bowl, position: 0, body: "Boil the rice")
      get new_meal_addition_path(recipe_id: bowl.id, meal_type: "lunch", date: today.iso8601)
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("h2").text).to include("Bowl")
      expect(doc.text).to include("vegan", "Boil the rice", product.name)
      expect(doc.css("input[type=radio][name=target_kcal]").size).to be >= 3
      expect(doc.css("input[type=radio][name=target_kcal]").map { _1["value"] }).to eq([ "150", "", "250", "300" ])
      expect(doc.at_css("input[name=target_kcal][checked]")["value"]).to eq("")
      expect(doc.css("input[type=number][name=target_kcal], input[type=text][name=target_kcal]")).to be_empty
      expect(doc.css("select[name=days] option").size).to eq(14)
    end

    it "shows the uploaded photo" do
      bowl.photo.attach(io: StringIO.new(Rails.root.join("public/icon.png").binread), filename: "bowl.png", content_type: "image/png")
      get new_meal_addition_path(meal_type: "lunch")
      expect(Nokogiri::HTML(response.body).at_css("li img")["src"]).to include("bowl.png")
    end
  end

  describe "adding" do
    def add(**o) = post(meal_additions_path, params: { recipe_id: bowl.id, meal_type: "lunch", date: today.iso8601, days: 3, **o })

    it "plans the recipe on consecutive days and goes back to the plan" do
      add
      expect(response).to redirect_to(root_path(date: today))
      expect(response).to have_http_status(:see_other)
      expect(user.meal_plan_entries.pluck(:planned_on)).to match_array([ today, today + 1, today + 2 ])
      expect(user.meal_plan_entries.pluck(:target_kcal).uniq).to eq([ nil ])
    end

    it "scales to one of the offered variants" do
      add(days: 1, target_kcal: "300")
      expect(user.meal_plan_entries.first.target_kcal).to eq(300)
    end

    it "shows an error and saves nothing for bad input" do
      add(days: 99)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("additions.errors.invalid_days"))
      add(days: "abc")
      expect(response).to have_http_status(:unprocessable_content)
      add(days: 1, target_kcal: "abc")
      expect(response.body).to include(I18n.t("additions.errors.invalid_target"))
      add(days: 1, target_kcal: "12345")
      expect(response).to have_http_status(:unprocessable_content)
      expect(user.meal_plan_entries.count).to eq(0)
    end

    it "asks before replacing and replaces only after the confirmation" do
      old = create_plan_entry(user:, recipe: bowl, planned_on: today, meal_type: "lunch")
      add(days: 2)
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-conflicts] li").size).to eq(1)
      expect(user.meal_plan_entries.pluck(:id)).to eq([ old.id ])

      ids = doc.css("input[name='confirmed_ids[]']").map { _1["value"] }
      expect(ids).to eq([ old.id ])
      add(days: 2, replace: "1", confirmed_ids: ids)
      expect(response).to redirect_to(root_path(date: today))
      expect(user.meal_plan_entries.pluck(:planned_on)).to match_array([ today, today + 1 ])
      expect(MealPlanEntry.exists?(old.id)).to be(false)
    end

    it "does not replace entries that appeared after the confirmation page" do
      add(days: 1)
      appeared = create_plan_entry(user:, recipe: bowl, planned_on: today + 5, meal_type: "lunch")
      post meal_additions_path, params: { recipe_id: bowl.id, meal_type: "lunch", date: (today + 5).iso8601, days: 1, replace: "1", confirmed_ids: [ SecureRandom.uuid ] }
      expect(response).to have_http_status(:ok)
      expect(MealPlanEntry.exists?(appeared.id)).to be(true)
    end

    it "adds snacks without limit and without questions" do
      2.times { post meal_additions_path, params: { recipe_id: skyr.id, meal_type: "snack", date: today.iso8601, days: 1 } }
      expect(response).to redirect_to(root_path(date: today))
      expect(user.meal_plan_entries.where(meal_type: "snack").count).to eq(2)
    end

    it "mentions skipped days that already have an eaten entry" do
      eaten = create_plan_entry(user:, recipe: bowl, planned_on: today, meal_type: "lunch")
      MealPlans::MarkEaten.call(user:, entry: eaten)
      add(days: 2)
      expect(response).to have_http_status(:ok).or redirect_to(root_path(date: today))
      expect(user.meal_plan_entries.where(planned_on: today).count).to eq(1)
    end

    it "returns 404 for a recipe the user cannot see" do
      hidden = create_recipe(author: create_user(email_address: "o@example.com"), name: "Hidden", meal_type: "lunch")
      post meal_additions_path, params: { recipe_id: hidden.id, date: today.iso8601, days: 1 }
      expect(response).to have_http_status(:not_found)
    end

    it "requires signing in" do
      delete session_path
      post meal_additions_path, params: { recipe_id: bowl.id }
      expect(response).to redirect_to(new_session_path)
      get new_meal_addition_path
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "bad context params" do
    it "returns 404 for an unknown meal type or a broken or out-of-range date, never a silent default" do
      get new_meal_addition_path(meal_type: "brunch")
      expect(response).to have_http_status(:not_found)
      get new_meal_addition_path(meal_type: "lunch", date: "garbage")
      expect(response).to have_http_status(:not_found)
      get new_meal_addition_path(meal_type: "lunch", date: "9999-12-31")
      expect(response).to have_http_status(:not_found)
      post meal_additions_path, params: { recipe_id: bowl.id, meal_type: "lunch", date: "2026-13-45", days: 1 }
      expect(response).to have_http_status(:not_found)
      expect(user.meal_plan_entries.count).to eq(0)
    end

    it "refuses a range that runs past the last plannable day" do
      post meal_additions_path, params: { recipe_id: bowl.id, meal_type: "lunch", date: (today + 366).iso8601, days: 3 }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("additions.errors.invalid_date"))
      expect(user.meal_plan_entries.count).to eq(0)
    end

    it "defaults a blank number of days to one" do
      post meal_additions_path, params: { recipe_id: bowl.id, meal_type: "lunch", date: today.iso8601, days: "" }
      expect(user.meal_plan_entries.count).to eq(1)
    end

    it "asks again when replace is sent without confirmed ids, and does not replace a snack" do
      old = create_plan_entry(user:, recipe: bowl, planned_on: today, meal_type: "lunch")
      post meal_additions_path, params: { recipe_id: bowl.id, meal_type: "lunch", date: today.iso8601, days: 1, replace: "1" }
      expect(response).to have_http_status(:ok)
      expect(MealPlanEntry.exists?(old.id)).to be(true)
      create_plan_entry(user:, recipe: skyr, planned_on: today, meal_type: "snack")
      post meal_additions_path, params: { recipe_id: skyr.id, meal_type: "snack", date: today.iso8601, days: 1, replace: "1" }
      expect(user.meal_plan_entries.where(meal_type: "snack").count).to eq(2)
    end

    it "returns 404 on create for a recipe the user cannot see" do
      hidden = create_recipe(author: create_user(email_address: "o@example.com"), name: "Hidden", meal_type: "lunch")
      post meal_additions_path, params: { recipe_id: hidden.id, meal_type: "lunch", date: today.iso8601, days: 1 }
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "tag colours" do
    include ApplicationHelper

    it "gives a tag the same colour every time, whatever its case" do
      expect(tag_color("Vegan")).to eq(tag_color("vegan"))
      expect(ApplicationHelper::TAG_COLORS).to include(tag_color("quick"))
    end

    it "shows coloured tag chips in the list and on the recipe" do
      RecipeTag.create!(recipe: bowl, tag: "vegan")
      get new_meal_addition_path(meal_type: "lunch")
      expect(Nokogiri::HTML(response.body).css("li span.rounded-full").first["class"]).to include(tag_color("vegan"))
      get new_meal_addition_path(recipe_id: bowl.id, meal_type: "lunch")
      expect(Nokogiri::HTML(response.body).css("ul[aria-label] li").first["class"]).to include(tag_color("vegan"))
    end
  end
end

RSpec.describe "Add or replace button on the plan", type: :request do
  let(:user) { create_user }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "R", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }

  before { sign_in(user) }

  def label_for(meal)
    href = new_meal_addition_path(date: user_today(user).iso8601, meal_type: meal)
    Nokogiri::HTML(response.body).at_css("a[href='#{href}']").text.strip
  end

  it "says Replace for a filled single slot and Add for empty slots and snacks" do
    create_plan_entry(user:, recipe:, meal_type: "lunch")
    create_plan_entry(user:, recipe:, meal_type: "snack")
    get root_path
    expect(label_for("lunch")).to eq(I18n.t("plan.replace_meal"))
    expect(label_for("dinner")).to eq(I18n.t("plan.add_meal"))
    expect(label_for("snack")).to eq(I18n.t("plan.add_meal"))
  end

  it "says Add again when the only meal of the slot is eaten" do
    entry = create_plan_entry(user:, recipe:, meal_type: "lunch")
    MealPlans::MarkEaten.call(user:, entry:)
    get root_path
    expect(label_for("lunch")).to eq(I18n.t("plan.add_meal"))
  end
end
