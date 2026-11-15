class AddMealTypesToRecipes < ActiveRecord::Migration[8.1]
  def up
    add_column :recipes, :meal_types, :string, array: true, null: false, default: []
    execute "UPDATE recipes SET meal_types = ARRAY[meal_type]"
  end

  def down
    remove_column :recipes, :meal_types
  end
end
