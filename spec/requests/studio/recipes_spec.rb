require "rails_helper"

RSpec.describe "Studio recipes", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:other) { create_user(email_address: "o@example.com", role: "creator") }
  let!(:admin) { create_user(email_address: "d@example.com", role: "admin") }
  let!(:plain) { create_user(email_address: "p@example.com") }
  let!(:rice) { create_product(name: "Rice") }
  let!(:secret) { create_product(name: "Secret", owner: creator) }

  def make(user = creator, name: "Bowl") = Recipes::Create.call(user:, name:, meal_type: "lunch", batch_servings: 2).recipe

  it "403s a normal user and lists only own recipes for a creator" do
    sign_in(plain)
    get studio_recipes_path
    expect(response).to have_http_status(:forbidden)
    delete session_path
    make(creator, name: "Mine")
    make(other, name: "Theirs")
    sign_in(creator)
    get studio_recipes_path
    expect(response.body).to include("Mine")
    expect(response.body).not_to include("Theirs")
  end

  it "creates, edits ingredients/steps/tags, previews, publishes and unpublishes" do
    sign_in(creator)
    post studio_recipes_path, params: { recipe: { name: "Bowl", meal_types: %w[lunch], batch_servings: "2" } }
    r = creator.recipes.find_by!(name: "Bowl")
    expect(response).to redirect_to(edit_studio_recipe_path(r))
    patch publish_studio_recipe_path(r)
    post publish_studio_recipe_path(r)
    expect(r.reload.visibility).to eq("private")
    get edit_studio_recipe_path(r, q: "ric")
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("[data-product-result=Rice]")).to be_present
    expect(doc.at_css("[data-product-result=Secret]")).to be_nil
    post add_ingredient_studio_recipe_path(r), params: { product_id: rice.id, grams: "150,5" }
    expect(r.ingredients.first.grams.to_f).to eq(150.5)
    put replace_steps_studio_recipe_path(r), params: { steps: [ { body: "Cook", minutes: "5" }, { body: " ", minutes: "" }, { body: "Serve", minutes: "" } ] }
    put replace_tags_studio_recipe_path(r), params: { tags: "Quick, quick, High protein" }
    expect(r.steps.map(&:body)).to eq(%w[Cook Serve])
    expect(r.tags.map(&:tag)).to match_array([ "quick", "high protein" ])
    get edit_studio_recipe_path(r)
    expect(Nokogiri::HTML(response.body).at_css("[data-preview]").text).to include("Cook", "Rice")
    post publish_studio_recipe_path(r)
    expect(r.reload.visibility).to eq("public")
    post unpublish_studio_recipe_path(r)
    expect(r.reload.visibility).to eq("private")
    patch studio_recipe_path(r), params: { recipe: { name: "Bowl 2", meal_type: "dinner", batch_servings: "3" } }
    expect(r.reload.name).to eq("Bowl 2")
  end

  it "refuses to publish without ingredients or with a private product" do
    r = make
    expect(Recipes::Publish.call(user: creator, recipe: r).error).to eq(:no_ingredients)
    Recipes::AddIngredient.call(user: creator, recipe: r, product: secret, grams: 100)
    expect(Recipes::Publish.call(user: creator, recipe: r).error).to eq(:private_products)
    expect(Recipes::Publish.call(user: plain, recipe: make(plain, name: "X")).error).to eq(:not_allowed)
    expect(Recipes::Publish.call(user: other, recipe: r).error).to eq(:not_allowed)
  end

  it "does not let a creator touch someone else's recipe (404), but lets an admin" do
    theirs = make(other, name: "Theirs")
    sign_in(creator)
    get edit_studio_recipe_path(theirs)
    expect(response).to have_http_status(:not_found)
    patch studio_recipe_path(theirs), params: { recipe: { name: "Hacked", meal_type: "lunch", batch_servings: "1" } }
    delete studio_recipe_path(theirs)
    expect(theirs.reload.name).to eq("Theirs")
    delete session_path
    sign_in(admin)
    get edit_studio_recipe_path(theirs)
    expect(response).to have_http_status(:ok)
  end

  it "shows errors for a bad form and survives garbage params" do
    sign_in(creator)
    post studio_recipes_path, params: { recipe: { name: "", meal_type: "lunch", batch_servings: "1" } }
    expect(response).to have_http_status(:unprocessable_content)
    post studio_recipes_path, params: { recipe: "x" }
    r = make
    post add_ingredient_studio_recipe_path(r), params: { product_id: "nope", grams: "x" }
    put replace_steps_studio_recipe_path(r), params: { steps: "" }
    expect(response).to have_http_status(:see_other)
  end

  it "deletes own recipe only" do
    sign_in(creator)
    r = make
    expect { delete studio_recipe_path(r) }.to change(Recipe, :count).by(-1)
  end

  it "saves several times of day (main one follows day order) and keeps them on edit" do
    sign_in(creator)
    recipe = make
    patch studio_recipe_path(recipe), params: { recipe: { name: "Bowl", batch_servings: 2, meal_types: %w[dinner breakfast] } }
    recipe.reload
    expect(recipe.meal_types).to contain_exactly("dinner", "breakfast")
    expect(recipe.meal_type).to eq("breakfast")
    get edit_studio_recipe_path(recipe)
    html = Nokogiri::HTML(response.body)
    expect(html.css("input[name='recipe[meal_types][]'][checked]").map { _1["value"] }).to contain_exactly("breakfast", "dinner")
  end

  it "rejects an unknown time of day" do
    sign_in(creator)
    post studio_recipes_path, params: { recipe: { name: "X", batch_servings: 1, meal_types: %w[brunch] } }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "creates a recipe with steps, tags and times of day in one go" do
    sign_in(creator)
    get new_studio_recipe_path
    expect(response.body).to include("known-tags")
    post studio_recipes_path, params: { recipe: { name: "Full", batch_servings: 2, meal_types: %w[lunch dinner] },
                                        steps: [ { body: "Boil", minutes: "10" }, { body: "Serve", minutes: "" } ], tags: "quick, Rice" }
    recipe = Recipe.find_by!(name: "Full")
    expect(response).to redirect_to(edit_studio_recipe_path(recipe))
    expect(recipe.steps.map(&:body)).to eq(%w[Boil Serve])
    expect(recipe.tags.map(&:tag)).to contain_exactly("quick", "rice")
    expect(recipe.meal_types).to contain_exactly("lunch", "dinner")
  end

  it "offers my own tags as suggestions, but not tags from other creators' private recipes" do
    theirs = make(other, name: "Theirs")
    Recipes::ReplaceTags.call(user: other, recipe: theirs, tags: %w[highprotein])
    mine = make(creator, name: "Mine")
    Recipes::ReplaceTags.call(user: creator, recipe: mine, tags: %w[quickmeal])
    sign_in(creator)
    get new_studio_recipe_path
    expect(response.body).to include('value="quickmeal"')
    expect(response.body).not_to include('value="highprotein"')
  end
end

RSpec.describe "Studio recipe <-> plan shortcuts", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:other) { create_user(email_address: "o@example.com", role: "creator") }
  let!(:plan) { CreatorPlans::Save.call(user: creator, name: "Cut", days_count: 3).plan }

  it "creates a recipe straight from a plan day and puts it into that plan" do
    sign_in(creator)
    get edit_studio_plan_path(plan)
    expect(Nokogiri::HTML(response.body).css("[data-new-recipe-day]").size).to eq(3)
    get new_studio_recipe_path(plan_id: plan.id, day_index: 2, meal_type: "dinner")
    expect(Nokogiri::HTML(response.body).at_css("[data-target-plan]")).to be_present
    post studio_recipes_path, params: { plan_id: plan.id, day_index: 2, meal_type: "dinner", recipe: { name: "Fresh", batch_servings: 1, meal_types: %w[dinner] } }
    recipe = Recipe.find_by!(name: "Fresh")
    expect(response).to redirect_to(edit_studio_recipe_path(recipe, plan_id: plan.id))
    expect(plan.entries.map { [ _1.recipe_id, _1.day_index, _1.meal_type ] }).to eq([ [ recipe.id, 2, "dinner" ] ])
    get edit_studio_recipe_path(recipe, plan_id: plan.id)
    expect(Nokogiri::HTML(response.body).at_css("[data-back-to-plan]")).to be_present
  end

  it "adds an existing recipe to one's own plan, never to someone else's" do
    r = Recipes::Create.call(user: creator, name: "Mine", meal_type: "lunch", batch_servings: 1).recipe
    sign_in(creator)
    post add_to_plan_studio_recipe_path(r), params: { plan_id: plan.id, day_index: 1, meal_type: "lunch" }
    expect(plan.entries.count).to eq(1)
    theirs = CreatorPlans::Save.call(user: other, name: "Theirs", days_count: 2).plan
    post add_to_plan_studio_recipe_path(r), params: { plan_id: theirs.id, day_index: 1, meal_type: "lunch" }
    expect(theirs.entries.count).to eq(0)
  end

  it "ignores someone else's plan_id when creating" do
    theirs = CreatorPlans::Save.call(user: other, name: "Theirs", days_count: 2).plan
    sign_in(creator)
    post studio_recipes_path, params: { plan_id: theirs.id, day_index: 1, meal_type: "lunch", recipe: { name: "Z", batch_servings: 1, meal_types: %w[lunch] } }
    expect(theirs.entries.count).to eq(0)
    expect(Recipe.find_by(name: "Z")).to be_present
  end
end
