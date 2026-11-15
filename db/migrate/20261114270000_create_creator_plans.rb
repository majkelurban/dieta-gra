class CreateCreatorPlans < ActiveRecord::Migration[8.1]
  def change
    create_table :creator_plans, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :author, null: false, type: :uuid, foreign_key: { to_table: :users, on_delete: :cascade }
      t.string :name, null: false
      t.text :description
      t.integer :days_count, null: false, default: 7
      t.integer :kcal_base
      t.string :visibility, null: false, default: "private"
      t.decimal :price, precision: 8, scale: 2
      t.timestamps
      t.check_constraint "days_count BETWEEN 1 AND 28", name: "creator_plans_days_count_check"
      t.check_constraint "visibility IN ('private', 'public')", name: "creator_plans_visibility_check"
    end
    add_index :creator_plans, %i[author_id name], unique: true

    create_table :creator_plan_entries, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :creator_plan, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :recipe, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.integer :day_index, null: false
      t.string :meal_type, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
      t.check_constraint "day_index BETWEEN 1 AND 28", name: "creator_plan_entries_day_index_check"
      t.check_constraint "meal_type IN ('breakfast', 'lunch', 'dinner', 'snack')", name: "creator_plan_entries_meal_type_check"
    end
    add_index :creator_plan_entries, %i[creator_plan_id day_index meal_type position], name: "index_creator_plan_entries_order"
  end
end
