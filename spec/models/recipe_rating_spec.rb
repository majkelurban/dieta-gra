require "rails_helper"

RSpec.describe RecipeRating do
  let(:user) { create_user }
  let(:recipe) { create_recipe(author: user) }

  it "is unique per user and recipe and the database checks the score" do
    described_class.create!(user:, recipe:, score: 0)
    expect(described_class.new(user:, recipe:, score: 1)).not_to be_valid
    expect { described_class.new(user:, recipe: create_recipe(author: user, name: "B"), score: 5).save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "goes away with the recipe or the user" do
    described_class.create!(user:, recipe:, score: 1)
    expect { recipe.destroy! }.to change(described_class, :count).by(-1)
    other = create_recipe(author: user, name: "B")
    described_class.create!(user:, recipe: other, score: 0)
    expect { user.destroy! }.to change(described_class, :count).by(-1)
  end
end
