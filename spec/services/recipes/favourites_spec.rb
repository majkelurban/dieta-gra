require "rails_helper"

RSpec.describe Recipes::Favourites do
  let!(:user) { create_user }

  it "returns liked recipes, latest rated first, only for this user" do
    a = create_recipe(author: user, name: "A")
    b = create_recipe(author: user, name: "B")
    c = create_recipe(author: user, name: "C")
    Recipes::Rate.call(user:, recipe: a, score: 1)
    Recipes::Rate.call(user:, recipe: b, score: 1)
    Recipes::Rate.call(user:, recipe: c, score: -1)
    Recipes::Rate.call(user: create_user(email_address: "o@example.com"), recipe: c, score: 1)
    RecipeRating.find_by(user:, recipe: a).update!(updated_at: 1.minute.from_now)
    expect(described_class.call(user:).map(&:name)).to eq(%w[A B])
  end

  it "drops a favourite that is no longer visible" do
    author = create_user(email_address: "author@example.com")
    recipe = create_recipe(author:, name: "Shared", visibility: "public")
    Recipes::Rate.call(user:, recipe:, score: 1)
    expect(described_class.call(user:).map(&:name)).to eq(%w[Shared])
    recipe.update!(visibility: "private")
    expect(described_class.call(user:)).to eq([])
  end

  it "is empty without a user" do
    expect(described_class.call(user: nil)).to eq([])
  end
end
