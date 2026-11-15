class AllowPlanOnlyRecipes < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :recipes, name: "recipes_visibility_check"
    add_check_constraint :recipes, "visibility IN ('private', 'public', 'plan_only')", name: "recipes_visibility_check"
  end

  def down
    execute "UPDATE recipes SET visibility = 'private' WHERE visibility = 'plan_only'"
    remove_check_constraint :recipes, name: "recipes_visibility_check"
    add_check_constraint :recipes, "visibility IN ('private', 'public')", name: "recipes_visibility_check"
  end
end
