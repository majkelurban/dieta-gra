class RenameRecipesServingsToBatchServings < ActiveRecord::Migration[8.1]
  def change
    # One logged meal is always one portion. This column is only a hint: how many portions it is
    # convenient to cook in one batch (used to suggest for how many days to plan the meal).
    remove_check_constraint :recipes, "servings BETWEEN 1 AND 100", name: "recipes_servings_check"
    rename_column :recipes, :servings, :batch_servings
    add_check_constraint :recipes, "batch_servings BETWEEN 1 AND 100", name: "recipes_batch_servings_check"
  end
end
