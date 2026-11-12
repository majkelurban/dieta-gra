require "rails_helper"

RSpec.describe MealPlans::FitToGoal do
  let!(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:big) { create_recipe(author: user, name: "Big", meal_type: "dinner").tap { add_ingredient(recipe: _1, product:, grams: 600) } }
  let(:small) { create_recipe(author: user, name: "Small", meal_type: "breakfast").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:dinner) { create_plan_entry(user:, recipe: big, meal_type: "dinner") }
  let!(:breakfast) { create_plan_entry(user:, recipe: small, meal_type: "breakfast") }

  before { UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 1600) }

  def call(ids = [ dinner.id, breakfast.id ], **o) = described_class.call(user:, date: today, entry_ids: ids, **o)

  it "splits the budget in proportion to the current energy and rounds to 5 kcal" do
    res = call
    expect(res).to be_success
    expect(res.budget).to eq(1600)
    expect(res.rows.map { [ _1.entry.id, _1.from_kcal, _1.to_kcal ] }).to contain_exactly([ dinner.id, 600, 1200 ], [ breakfast.id, 200, 400 ])
    expect(res.day_total).to eq(1600)
    expect(res.saved).to be(false)
  end

  it "does not write on a preview" do
    expect { call }.not_to change { MealPlanEntry.pluck(:id, :target_kcal) }
  end

  it "keeps the entries that were not chosen and takes them off the budget" do
    res = call([ dinner.id ])
    expect(res.fixed).to eq(200)
    expect(res.rows.map(&:to_kcal)).to eq([ 1400 ])
    expect(res.day_total).to eq(1600)
  end

  it "takes eaten food off the budget and never touches eaten entries" do
    eaten = create_plan_entry(user:, recipe: small, meal_type: "snack", target_kcal: 300)
    MealPlans::MarkEaten.call(user:, entry: eaten)
    res = call
    expect(res.eaten).to eq(300)
    expect(res.budget).to eq(1300)
    expect(call([ eaten.id ]).error).to eq(:not_found)
  end

  it "counts snacks like any other chosen entry" do
    snack = create_plan_entry(user:, recipe: small, meal_type: "snack")
    res = call([ dinner.id, breakfast.id, snack.id ])
    expect(res.rows.sum(&:to_kcal)).to be_within(10).of(1600)
  end

  it "saves in one go, drops the pantry reservations and leaves the others alone" do
    other = create_plan_entry(user:, recipe: small, meal_type: "snack", target_kcal: 250)
    res = call([ dinner.id, breakfast.id ], apply: true)
    expect(res).to be_success
    expect(res.saved).to be(true)
    expect(dinner.reload.target_kcal).to be > 600
    expect(other.reload.target_kcal).to eq(250)
    expect(MealPlanEntry.where(id: [ dinner.id, breakfast.id ]).sum(:target_kcal) + 250).to be_within(10).of(1600)
  end

  it "saves nothing when one entry cannot be scaled" do
    allow(Recipes::Scale).to receive(:call).and_wrap_original do |m, **kw|
      kw[:recipe] == small && kw[:target_kcal] != 200 ? Recipes::Scale::Result.new(lines: [], totals: nil, factor: nil, deviation_kcal: nil, error: :target_too_low) : m.call(**kw)
    end
    res = call(apply: true)
    expect(res.error).to eq(:cannot_scale)
    expect(res.failed_entry).to eq(breakfast)
    expect(MealPlanEntry.pluck(:target_kcal)).to eq([ nil, nil ])
  end

  it "fails with :no_budget when the day is already full" do
    UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 500)
    expect(call([ dinner.id ]).budget).to eq(300)
    UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 200)
    res = call([ dinner.id ])
    expect(res.error).to eq(:no_budget)
    expect(res.budget).to eq(0)
  end

  it "fails for a recipe that cannot be calculated" do
    empty = create_recipe(author: user, name: "Empty", meal_type: "snack")
    entry = create_plan_entry(user:, recipe: empty, meal_type: "snack")
    res = call([ dinner.id, entry.id ])
    expect(res.error).to eq(:cannot_calculate)
    expect(res.failed_entry).to eq(entry)
  end

  it "validates the input" do
    expect(described_class.call(user: nil, date: today, entry_ids: [ dinner.id ]).error).to eq(:user_required)
    expect(call([]).error).to eq(:no_entries)
    expect(call(nil).error).to eq(:no_entries)
    expect(described_class.call(user:, date: "x", entry_ids: [ dinner.id ]).error).to eq(:invalid_date)
    expect(described_class.call(user:, date: "9999-01-01", entry_ids: [ dinner.id ]).error).to eq(:invalid_date)
    expect(call([ SecureRandom.uuid ]).error).to eq(:not_found)
    UserGoal.where(user_id: user.id).delete_all
    expect(call.error).to eq(:no_goal)
  end

  it "does not reach other users' entries or other days" do
    other = create_user(email_address: "o@example.com")
    foreign = create_plan_entry(user: other, recipe: create_recipe(author: other, name: "X", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 100) })
    tomorrow = create_plan_entry(user:, recipe: small, planned_on: today + 1)
    expect(call([ foreign.id ]).error).to eq(:not_found)
    expect(call([ tomorrow.id ]).error).to eq(:not_found)
  end
end

RSpec.describe MealPlans::FitToGoal, "guards" do
  let!(:user) { create_user }
  let(:today) { user_today(user) }
  let(:product) { create_product(owner: user, kcal_100g: 100) }
  let(:recipe) { create_recipe(author: user, name: "R", meal_type: "lunch").tap { add_ingredient(recipe: _1, product:, grams: 200) } }
  let!(:a) { create_plan_entry(user:, recipe:, meal_type: "lunch") }
  let!(:b) { create_plan_entry(user:, recipe:, meal_type: "dinner") }

  before { UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 1000) }

  def call(ids = [ a.id ], **o) = described_class.call(user:, date: today, entry_ids: ids, **o)

  it "refuses a budget smaller than STEP per chosen meal" do
    UserGoal.find_by!(user_id: user.id).update!(calorie_goal: 203)
    expect(call([ a.id ]).error).to eq(:no_budget)
  end

  it "fails when an unchosen meal cannot be calculated instead of counting it as 0" do
    broken = create_plan_entry(user:, recipe: create_recipe(author: user, name: "E", meal_type: "snack"), meal_type: "snack")
    res = call
    expect(res.error).to eq(:cannot_calculate)
    expect(res.failed_entry).to eq(broken)
  end

  it "fails with :off_target when the recipes cannot reach the goal" do
    allow(Recipes::Scale).to receive(:call).and_wrap_original do |m, **kw|
      r = m.call(**kw)
      kw[:target_kcal] == 800 ? Recipes::Scale::Result.new(lines: r.lines, totals: r.totals.with(kcal: 100), factor: r.factor, deviation_kcal: 0, error: nil) : r
    end
    expect(call.error).to eq(:off_target)
  end

  it "refuses past days and more than MAX_ENTRIES ids" do
    expect(described_class.call(user:, date: today - 1, entry_ids: [ a.id ]).error).to eq(:invalid_date)
    expect(call(Array.new(101) { SecureRandom.uuid }).error).to eq(:no_entries)
  end

  it "does not save when the digest of the preview no longer matches" do
    digest = call([ a.id ]).digest
    MealPlans::MarkEaten.call(user:, entry: b)
    res = call([ a.id ], apply: true, digest:)
    expect(res.error).to eq(:changed)
    expect(a.reload.target_kcal).to be_nil
  end

  it "saves with a matching digest and gives the same result when repeated" do
    digest = call([ a.id, b.id ]).digest
    first = call([ a.id, b.id ], apply: true, digest:)
    expect(first).to be_success
    second = call([ a.id, b.id ], apply: true)
    expect(second.rows.map(&:to_kcal)).to eq(first.rows.map(&:to_kcal))
  end

  it "rescales entries that already have a target" do
    a.update!(target_kcal: 100)
    res = call([ a.id, b.id ], apply: true)
    expect(res.rows.sum(&:to_kcal)).to be_within(10).of(1000)
  end
end
