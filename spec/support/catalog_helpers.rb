module CatalogHelpers
  def create_category(name: "Dairy")
    ProductCategory.find_or_create_by!(name:)
  end

  def create_product(owner: nil, category: create_category, **overrides)
    Product.create!(product_attributes(**overrides).merge(category:, owner_user: owner))
  end

  def recipe_attributes(**overrides)
    { name: "Overnight oats", meal_type: "breakfast" }.merge(overrides)
  end

  def create_recipe(author:, **overrides)
    Recipe.create!(recipe_attributes(**overrides).merge(author:))
  end

  def add_ingredient(recipe:, product:, **overrides)
    RecipeIngredient.create!({ grams: 100 }.merge(overrides).merge(recipe:, product:))
  end

  def product_attributes(**overrides)
    { name: "Cottage cheese", kcal_100g: 98, protein_100g: 11, fat_100g: 4.3, carbs_100g: 3.4 }.merge(overrides)
  end
end

RSpec.configure { |c| c.include CatalogHelpers }
