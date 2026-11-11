require "rails_helper"

RSpec.describe Recipes::Create do
  let!(:user) { create_user }
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:admin) { create_user(email_address: "admin@example.com", role: "admin") }

  def call(as: user, **attrs) = described_class.call(user: as, **recipe_attributes, **attrs)

  # Skips model validations so the database itself (unique index, foreign key) has the last word.
  def skip_validations
    allow(Recipe).to receive(:new).and_wrap_original do |original, *args|
      original.call(*args).tap { |recipe| allow(recipe).to receive(:valid?).and_return(true) }
    end
  end

  it "creates a private recipe authored by the user" do
    result = call(batch_servings: 2, prep_minutes: 10, notes: "Soak overnight")
    expect(result).to be_success
    expect(result.recipe).to have_attributes(author: user, visibility: "private", quality: "estimate", batch_servings: 2)
  end

  describe "publishing and the dietitian mark" do
    it "lets a creator and an admin publish a recipe" do
      expect(call(as: creator, visibility: "public")).to be_success
      expect(call(as: admin, visibility: "public")).to be_success
    end

    it "lets a creator set public and dietitian together" do
      expect(call(as: creator, visibility: "public", quality: "dietitian")).to be_success
    end

    it "refuses a public recipe from a regular user and saves nothing" do
      result = nil
      expect { result = call(visibility: "public") }.not_to change(Recipe, :count)
      expect(result.recipe.errors[:visibility]).to eq([ "Only creators and admins can publish recipes" ])
    end

    it "refuses the dietitian quality from a regular user" do
      result = call(quality: "dietitian")
      expect(result).not_to be_success
      expect(result.recipe.errors[:quality]).to eq([ "Only creators and admins can mark a recipe as dietitian" ])
      expect(call(as: creator, quality: "dietitian")).to be_success
    end

    it "reports only the visibility error when both guards trip" do
      result = call(visibility: "public", quality: "dietitian")
      expect(result.recipe.errors.attribute_names).to eq([ :visibility ])
    end

    it "applies the guard to symbol values too" do
      expect(call(visibility: :public)).not_to be_success
      expect(call(quality: :dietitian)).not_to be_success
    end

    it "rejects bogus and nil values from a regular user through validation" do
      %i[visibility quality].each do |attr|
        [ "bogus", nil ].each do |value|
          result = nil
          expect { result = call(attr => value) }.not_to change(Recipe, :count)
          expect(result).not_to be_success
          expect(result.recipe.errors[attr]).to be_present
        end
      end
    end

    it "keeps old public recipes public but refuses new ones after the author loses the creator role" do
      kept = call(as: creator, visibility: "public").recipe
      creator.update!(role: "user")
      expect(call(as: creator, visibility: "public", name: "New one")).not_to be_success
      expect(call(as: creator, name: "Private one")).to be_success
      expect(kept.reload.visibility).to eq("public")
    end
  end

  it "ignores attributes outside the recipe list, such as author_id" do
    expect(call(author_id: creator.id).recipe.author).to eq(user)
  end

  it "fails with validation errors for invalid data" do
    result = call(batch_servings: 0)
    expect(result).not_to be_success
    expect(result.recipe.errors[:batch_servings]).to be_present
  end

  it "fails for a duplicate name of the same author, but allows it for another author" do
    call
    expect(call).not_to be_success
    expect(call(as: creator)).to be_success
  end

  it "refuses a missing user without raising" do
    result = described_class.call(user: nil, **recipe_attributes)
    expect(result).not_to be_success
    expect(result.recipe.errors[:author]).to eq([ "must exist" ])
  end

  it "turns a real unique-index hit after validation (race) into a failed result" do
    call
    skip_validations
    result = call
    expect(result).not_to be_success
    expect(result.recipe.errors[:name]).to eq([ "has already been taken" ])
    expect(Recipe.count).to eq(1)
  end

  it "turns a real foreign-key violation (author deleted in the meantime) into a failed result" do
    ghost = create_user(email_address: "ghost@example.com")
    User.where(id: ghost.id).delete_all
    skip_validations
    result = call(as: ghost)
    expect(result).not_to be_success
    expect(result.recipe.errors[:author]).to eq([ "must exist" ])
  end

  it "stays usable inside an outer transaction after a real duplicate hit" do
    call
    ActiveRecord::Base.transaction do
      skip_validations
      expect(call).not_to be_success
      expect(call(name: "Another")).to be_success
    end
  end
end
