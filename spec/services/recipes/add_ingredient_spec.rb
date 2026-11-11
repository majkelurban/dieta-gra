require "rails_helper"

RSpec.describe Recipes::AddIngredient do
  let!(:author) { create_user }
  let!(:admin) { create_user(email_address: "admin@example.com", role: "admin") }
  let!(:stranger) { create_user(email_address: "s@example.com") }
  let!(:recipe) { create_recipe(author:) }
  let!(:global) { create_product(name: "Oats") }

  def call(as: author, to: recipe, product: global, **attrs) = described_class.call(user: as, recipe: to, product:, grams: 50, **attrs)

  def skip_validations
    allow(RecipeIngredient).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |line| allow(line).to receive(:valid?).and_return(true) }
    end
  end

  it "adds a line for the author and keeps it out of memory when refused" do
    result = call(original_text: "50 g oats", position: 1)
    expect(result).to be_success
    expect(result.ingredient).to have_attributes(recipe_id: recipe.id, product_id: global.id, grams: 50, position: 1)
    expect(call(as: stranger, product: create_product(name: "Milk"))).not_to be_success
    expect(recipe.ingredients.reload.size).to eq(1)
  end

  it "lets an admin add to any recipe" do
    expect(call(as: admin)).to be_success
  end

  it "refuses a stranger, a nil user, and saves nothing" do
    [ stranger, nil ].each do |u|
      result = nil
      expect { result = call(as: u) }.not_to change(RecipeIngredient, :count)
      expect(result.ingredient.errors[:base]).to eq([ "You are not allowed to change ingredients of this recipe" ])
    end
  end

  describe "which products are usable" do
    let!(:mine) { create_product(owner: author, name: "My jam") }
    let!(:theirs) { create_product(owner: stranger, name: "Their jam") }

    it "allows the author's private product in a private recipe" do
      expect(call(product: mine)).to be_success
    end

    it "refuses somebody else's private product" do
      result = call(product: theirs)
      expect(result.ingredient.errors[:base]).to eq([ "This product cannot be used in this recipe" ])
    end

    it "refuses a private product in a public recipe, allows a global one" do
      creator = create_user(email_address: "c@example.com", role: "creator")
      pub = create_recipe(author: creator, name: "Public", visibility: "public")
      own_private = create_product(owner: creator, name: "Creator jam")
      expect(call(as: creator, to: pub, product: own_private)).not_to be_success
      expect(call(as: creator, to: pub, product: global)).to be_success
    end
  end

  it "ignores attributes outside the list, such as recipe_id" do
    other = create_recipe(author: stranger, name: "Other")
    expect(call(recipe_id: other.id).ingredient.recipe_id).to eq(recipe.id)
  end

  it "fails on invalid data, nil recipe, nil product" do
    expect(call(grams: 0)).not_to be_success
    expect(call(to: nil).ingredient.errors[:recipe]).to eq([ "must exist" ])
    expect(call(product: nil).ingredient.errors[:product]).to eq([ "must exist" ])
  end

  it "validates piece rounding against the product" do
    result = call(rounding: "whole")
    expect(result.ingredient.errors[:rounding]).to eq([ "needs a product with a piece weight (grams per piece)" ])
    egg = create_product(name: "Egg", grams_per_piece: 55)
    expect(call(product: egg, rounding: "whole")).to be_success
  end

  it "fails when the product is already in the recipe, also on a real index hit" do
    call
    expect(call).not_to be_success
    skip_validations
    result = call
    expect(result).not_to be_success
    expect(result.ingredient.errors[:product_id]).to eq([ "has already been taken" ])
    expect(RecipeIngredient.count).to eq(1)
  end

  it "fails on a real foreign-key violation (recipe deleted in the meantime)" do
    gone = create_recipe(author:, name: "Gone")
    Recipe.where(id: gone.id).delete_all
    skip_validations
    result = call(to: gone)
    expect(result).not_to be_success
    expect(result.ingredient.errors[:base]).to eq([ "This product cannot be used in this recipe" ])
  end

  it "stays usable inside an outer transaction after a duplicate" do
    call
    ActiveRecord::Base.transaction do
      skip_validations
      expect(call).not_to be_success
      expect(call(product: create_product(name: "Milk"))).to be_success
    end
  end
end
