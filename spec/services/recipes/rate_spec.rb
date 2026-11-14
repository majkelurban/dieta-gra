require "rails_helper"

RSpec.describe Recipes::Rate do
  let!(:user) { create_user }
  let(:recipe) { create_recipe(author: user) }

  def call(score, note: nil, u: user, r: recipe) = described_class.call(user: u, recipe: r, score:, note:)

  it "creates a rating and then updates the same row" do
    expect { expect(call(1, note: " tasty ")).to be_success }.to change(RecipeRating, :count).by(1)
    expect(RecipeRating.last).to have_attributes(score: 1, note: "tasty")
    expect { call(-1) }.not_to change(RecipeRating, :count)
    expect(RecipeRating.last).to have_attributes(score: -1, note: nil)
  end

  it "refuses scores that are not -1, 0 or 1" do
    [ 2, -2, "1", 1.0, nil, true ].each do |bad|
      result = call(bad)
      expect(result).not_to be_success
      expect(result.rating.errors.of_kind?(:base, :invalid_score)).to be(true)
    end
    expect(RecipeRating.count).to eq(0)
  end

  it "refuses a too long note and a non-text note" do
    expect(call(1, note: "a" * 201)).not_to be_success
    expect(call(1, note: [ "x" ]).rating.errors.of_kind?(:base, :note_invalid)).to be(true)
    expect(call(1, note: "a" * 200)).to be_success
  end

  it "refuses no user and no recipe" do
    expect(call(1, u: nil)).not_to be_success
    expect(call(1, r: nil)).not_to be_success
  end

  it "keeps the stored note when no note is passed, and clears it with an explicit nil" do
    call(1, note: "good")
    described_class.call(user:, recipe:, score: 0)
    expect(RecipeRating.last).to have_attributes(score: 0, note: "good")
    call(0, note: nil)
    expect(RecipeRating.last.note).to be_nil
  end

  it "refuses a recipe the user cannot see" do
    other = create_user(email_address: "o@example.com")
    private_recipe = create_recipe(author: other, name: "Secret")
    result = call(1, r: private_recipe)
    expect(result).not_to be_success
    expect(result.rating.errors.of_kind?(:base, :not_found)).to be(true)
    expect(RecipeRating.count).to eq(0)
  end

  it "retries once after a parallel insert and ends with one row" do
    calls = 0
    allow(RecipeRating).to receive(:find_or_initialize_by).and_wrap_original do |m, *args, **kw|
      calls += 1
      raise ActiveRecord::RecordNotUnique, "dup" if calls == 1

      m.call(*args, **kw)
    end
    expect(call(1)).to be_success
    expect(RecipeRating.count).to eq(1)
  end

  it "gives up after a few attempts instead of looping" do
    allow(RecipeRating).to receive(:find_or_initialize_by).and_raise(ActiveRecord::RecordNotUnique, "dup")
    result = call(1)
    expect(result).not_to be_success
    expect(RecipeRating).to have_received(:find_or_initialize_by).exactly(3).times
  end

  it "keeps ratings of two users apart" do
    other = create_user(email_address: "o@example.com")
    recipe.update!(visibility: "public")
    call(1)
    call(-1, u: other)
    expect(RecipeRating.where(recipe:).pluck(:score)).to contain_exactly(1, -1)
  end
end
