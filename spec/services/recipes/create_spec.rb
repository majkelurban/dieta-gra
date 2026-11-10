require "rails_helper"

RSpec.describe Recipes::Create do
  let!(:user) { create_user }
  let!(:creator) { create_user(email_address: "c@example.com").tap { |u| u.update!(role: "creator") } }
  let!(:admin) { create_user(email_address: "admin@example.com").tap { |u| u.update!(role: "admin") } }

  def call(as: user, **attrs) = described_class.call(user: as, **recipe_attributes, **attrs)

  it "creates a private recipe authored by the user" do
    result = call(servings: 2, prep_minutes: 10, notes: "Soak overnight")
    expect(result).to be_success
    expect(result.recipe).to have_attributes(author: user, visibility: "private", quality: "estimate", servings: 2)
  end

  it "lets a creator and an admin publish a recipe" do
    expect(call(as: creator, visibility: "public")).to be_success
    expect(call(as: admin, visibility: "public", name: "Other")).to be_success
  end

  it "refuses a public recipe from a regular user and saves nothing" do
    result = nil
    expect { result = call(visibility: "public") }.not_to change(Recipe, :count)
    expect(result).not_to be_success
    expect(result.recipe.errors[:visibility]).to eq([ "Only creators and admins can publish recipes" ])
  end

  it "lets only a creator or an admin set the dietitian quality" do
    result = call(quality: "dietitian")
    expect(result).not_to be_success
    expect(result.recipe.errors[:quality]).to eq([ "Only creators and admins can mark a recipe as dietitian" ])
    expect(call(as: creator, quality: "dietitian")).to be_success
  end

  it "ignores attributes outside the recipe list, such as author_id" do
    result = call(author_id: creator.id)
    expect(result.recipe.author).to eq(user)
  end

  it "fails with validation errors for invalid data" do
    result = call(servings: 0)
    expect(result).not_to be_success
    expect(result.recipe.errors[:servings]).to be_present
  end

  it "fails for a duplicate name of the same author, but allows it for another author" do
    call
    expect(call).not_to be_success
    expect(call(as: creator)).to be_success
  end

  it "refuses a missing user without raising" do
    result = described_class.call(user: nil, **recipe_attributes)
    expect(result).not_to be_success
    expect(result.recipe.errors[:author]).to eq([ "must exist" ]).or eq([ "can't be blank" ])
  end

  it "returns a failed result instead of raising when the unique index is hit after validation (race)" do
    call
    allow(Recipe).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |recipe| allow(recipe).to receive(:save).and_raise(ActiveRecord::RecordNotUnique) }
    end
    result = call
    expect(result).not_to be_success
    expect(result.recipe.errors[:name]).to eq([ "has already been taken" ])
  end

  it "fails when the author was deleted in the meantime" do
    allow(Recipe).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |recipe| allow(recipe).to receive(:save).and_raise(ActiveRecord::InvalidForeignKey) }
    end
    result = call
    expect(result).not_to be_success
    expect(result.recipe.errors[:author]).to be_present
  end

  it "stays usable inside an outer transaction after a failed duplicate" do
    call
    ActiveRecord::Base.transaction do
      expect(call).not_to be_success
      expect(call(name: "Another")).to be_success
    end
  end
end
