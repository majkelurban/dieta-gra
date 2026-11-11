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

module VariantHelpers
  def variant_attributes(**overrides)
    { brand: "Piatnica", name: "High protein", kcal_100g: 60, protein_100g: 10, fat_100g: 0.2, carbs_100g: 4 }.merge(overrides)
  end

  def create_variant(product:, owner: nil, **overrides)
    ProductVariant.create!(variant_attributes(**overrides).merge(product:, owner_user: owner))
  end
end

RSpec.configure { |c| c.include VariantHelpers }

module PlanHelpers
  def user_today(user) = Time.use_zone(user.time_zone) { Time.zone.today }

  def create_plan_entry(user:, recipe:, **overrides)
    MealPlanEntry.create!({ planned_on: user_today(user), meal_type: "lunch", position: 0 }.merge(overrides).merge(user:, recipe:))
  end
end

RSpec.configure { |c| c.include PlanHelpers }
