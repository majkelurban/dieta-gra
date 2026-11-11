class RemoveQualityFromRecipes < ActiveRecord::Migration[8.1]
  def change
    # Who made a recipe is known from its author (and the author's role), so no separate mark is needed.
    remove_check_constraint :recipes, "quality IN ('dietitian', 'estimate')", name: "recipes_quality_check"
    remove_column :recipes, :quality, :string, null: false, default: "estimate"
  end
end
