module CatalogHelpers
  def create_category(name: "Dairy")
    ProductCategory.create!(name:)
  end

  def product_attributes(**overrides)
    { name: "Cottage cheese", kcal_100g: 98, protein_100g: 11, fat_100g: 4.3, carbs_100g: 3.4 }.merge(overrides)
  end
end

RSpec.configure { |c| c.include CatalogHelpers }
