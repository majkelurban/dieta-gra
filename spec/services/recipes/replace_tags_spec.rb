require "rails_helper"

RSpec.describe Recipes::ReplaceTags do
  let!(:author) { create_user }
  let!(:admin) { create_user(email_address: "admin@example.com", role: "admin") }
  let!(:stranger) { create_user(email_address: "s@example.com") }
  let!(:recipe) { create_recipe(author:) }

  def call(list, as: author, to: recipe) = described_class.call(user: as, recipe: to, tags: list)

  def tags = recipe.tags.reload.map(&:tag)

  it "stores normalized tags and drops duplicates after normalization" do
    expect(call([ "Vegan", " vegan ", "High  Protein" ])).to be_success
    expect(tags).to eq([ "high protein", "vegan" ])
  end

  it "replaces earlier tags; an empty list clears them" do
    call(%w[a b])
    expect(call(%w[c])).to be_success
    expect(tags).to eq(%w[c])
    expect(call([])).to be_success
    expect(tags).to eq([])
  end

  it "lets an admin replace tags, refuses a stranger and nil, and leaves tags untouched" do
    call(%w[keep])
    expect(call(%w[x], as: admin)).to be_success
    call(%w[keep])
    [ stranger, nil ].each { |u| expect(call(%w[hack], as: u).error).to eq(:not_allowed) }
    expect(tags).to eq(%w[keep])
  end

  it "is all or nothing for a blank or too long tag" do
    call(%w[keep])
    expect(call([ "fine", " " ]).error).to eq(:invalid)
    expect(call([ "a" * 51 ]).error).to eq(:invalid)
    expect(tags).to eq(%w[keep])
  end

  it "lowercases Polish letters and dedupes them" do
    expect(call([ "ŁÓDŹ", "łódź", "Żurek" ])).to be_success
    expect(tags).to eq([ "łódź", "żurek" ])
  end

  it "exposes errors per tag and collapses blanks into one invalid tag" do
    result = call([ "", " ", "ok" ])
    expect(result.error).to eq(:invalid)
    expect(result.tags.map { _1.errors.any? }).to eq([ true, false ])
  end

  it "rejects NUL bytes, bad encoding and counts duplicates toward the limit" do
    [ [ "a\0" ], [ "\xff" ] ].each { |l| expect(call(l).error).to eq(:invalid_input) }
    expect(call(Array.new(31, "same")).error).to eq(:too_many)
  end

  it "resets the caller's loaded association" do
    recipe.tags.load
    call(%w[a])
    expect(recipe.tags.loaded?).to be(false)
  end

  it "rejects wrong shapes and more than 30 tags" do
    [ nil, "x", [ 1 ], [ nil ] ].each { |l| expect(call(l).error).to eq(:invalid_input) }
    expect(call((1..31).map { "t#{_1}" }).error).to eq(:too_many)
    expect(call((1..30).map { "t#{_1}" })).to be_success
  end

  it "fails for a missing or deleted recipe" do
    expect(call(%w[a], to: nil).error).to eq(:recipe_missing)
    gone = create_recipe(author:, name: "Gone")
    Recipe.where(id: gone.id).delete_all
    expect(call(%w[a], to: gone).error).to eq(:recipe_gone)
  end

  it "checks authorization against fresh data" do
    stale = Recipe.find(recipe.id)
    Recipe.where(id: recipe.id).update_all(author_id: stranger.id)
    expect(call(%w[a], to: stale).error).to eq(:not_allowed)
  end
end
