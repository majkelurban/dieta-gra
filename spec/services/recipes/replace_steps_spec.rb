require "rails_helper"

RSpec.describe Recipes::ReplaceSteps do
  let!(:author) { create_user }
  let!(:admin) { create_user(email_address: "admin@example.com", role: "admin") }
  let!(:stranger) { create_user(email_address: "s@example.com") }
  let!(:recipe) { create_recipe(author:) }
  let(:steps) { [ { body: "Mix", minutes: 5 }, { body: "Bake", minutes: 30, hands_on: false } ] }

  def call(as: author, to: recipe, list: steps) = described_class.call(user: as, recipe: to, steps: list)

  def bodies = recipe.steps.reload.map(&:body)

  it "stores steps in order with positions from the index" do
    result = call
    expect(result).to be_success
    expect(recipe.steps.reload.map { [ _1.position, _1.body, _1.hands_on ] }).to eq([ [ 0, "Mix", true ], [ 1, "Bake", false ] ])
  end

  it "replaces earlier steps, also with fewer ones, and an empty list clears them" do
    call
    expect(call(list: [ { body: "Only" } ])).to be_success
    expect(bodies).to eq(%w[Only])
    expect(call(list: [])).to be_success
    expect(bodies).to eq([])
  end

  it "ignores position and recipe_id, and accepts string keys" do
    other = create_recipe(author: stranger, name: "Other")
    call(list: [ { "body" => "A", "position" => 9, "recipe_id" => other.id } ])
    expect(recipe.steps.reload.map(&:position)).to eq([ 0 ])
    expect(other.steps.reload).to be_empty
  end

  it "lets an admin replace steps" do
    expect(call(as: admin)).to be_success
  end

  it "refuses a stranger and a nil user, leaving existing steps untouched" do
    call
    [ stranger, nil ].each { |u| expect(call(as: u, list: [ { body: "Hack" } ]).error).to eq(:not_allowed) }
    expect(bodies).to eq(%w[Mix Bake])
  end

  it "is all or nothing: one invalid step changes nothing and exposes errors" do
    call
    result = call(list: [ { body: "Fine" }, { body: " " }, { body: "x", minutes: -1 } ])
    expect(result.error).to eq(:invalid)
    expect(result.steps.map { _1.errors.any? }).to eq([ false, true, true ])
    expect(bodies).to eq(%w[Mix Bake])
  end

  it "rejects wrong input shapes and too many steps" do
    [ nil, "x", [ "x" ], [ 1 ] ].each { |l| expect(call(list: l).error).to eq(:invalid_input) }
    expect(call(list: Array.new(101) { { body: "s" } }).error).to eq(:too_many)
    expect(call(list: Array.new(100) { { body: "s" } })).to be_success
  end

  it "rejects non-string bodies, bad minutes, non-boolean hands_on, NUL bytes and bad encoding as invalid input" do
    bad = [ { body: 123 }, { body: {} }, { body: [ "x" ] }, { body: "ok", minutes: "abc" }, { body: "ok", minutes: 2.5 },
            { body: "ok", hands_on: "false" }, { body: "ok", hands_on: nil }, { body: "a\0b" }, { body: "\xff" } ]
    bad.each { |step| expect(call(list: [ step ]).error).to eq(:invalid_input), step.inspect }
  end

  it "accepts minutes as a digit string and an omitted hands_on" do
    expect(call(list: [ { body: "ok", minutes: "5" } ])).to be_success
    expect(recipe.steps.reload.first).to have_attributes(minutes: 5, hands_on: true)
  end

  it "does not accept ActionController::Parameters (call to_h after permit)" do
    params = ActionController::Parameters.new(body: "x").permit(:body)
    expect(call(list: [ params ]).error).to eq(:invalid_input)
    expect(call(list: [ params.to_h ])).to be_success
  end

  it "resets the caller's loaded association" do
    recipe.steps.load
    call
    expect(recipe.steps.loaded?).to be(false)
  end

  it "restores old rows when authorization fails under the lock" do
    call
    stale = Recipe.find(recipe.id)
    Recipe.where(id: recipe.id).update_all(author_id: stranger.id)
    expect(call(to: stale).error).to eq(:not_allowed)
    expect(RecipeStep.where(recipe_id: recipe.id).count).to eq(2)
  end

  it "fails for a missing recipe" do
    expect(call(to: nil).error).to eq(:recipe_missing)
  end

  it "fails when the recipe was deleted in the meantime" do
    gone = create_recipe(author:, name: "Gone")
    Recipe.where(id: gone.id).delete_all
    expect(call(to: gone).error).to eq(:recipe_gone)
  end

  it "checks authorization against fresh data (author changed after the object was loaded)" do
    stale = Recipe.find(recipe.id)
    Recipe.where(id: recipe.id).update_all(author_id: stranger.id)
    expect(call(to: stale).error).to eq(:not_allowed)
  end

  it "works inside an outer transaction and rolls back to the savepoint on failure" do
    call
    ActiveRecord::Base.transaction do
      expect(call(list: [ { body: "" } ])).not_to be_success
      expect(bodies).to eq(%w[Mix Bake]) # the failed call restored the old rows
      expect(call(list: [ { body: "New" } ])).to be_success
    end
    expect(bodies).to eq(%w[New])
  end
end
