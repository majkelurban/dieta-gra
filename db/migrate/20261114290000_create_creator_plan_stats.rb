class CreateCreatorPlanStats < ActiveRecord::Migration[8.1]
  def change
    # Who follows which plan, and whether they let the creator see anonymous aggregates. Never shown to the creator.
    create_table :creator_plan_followings, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :creator_plan, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.date :started_on, null: false
      t.boolean :share_stats, null: false, default: true
      t.timestamps
    end
    add_index :creator_plan_followings, %i[user_id creator_plan_id], unique: true

    # Daily cache of aggregates only. A row with enough_data = false carries no numbers (fewer than 5 active people).
    create_table :creator_plan_stats, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :creator_plan, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.date :day, null: false
      t.boolean :enough_data, null: false, default: false
      t.integer :active_users
      t.integer :new_users
      t.integer :dropped_users
      t.decimal :meals_eaten_pct, precision: 5, scale: 1
      t.jsonb :streak_buckets
      t.jsonb :weight_change_buckets
      t.jsonb :top_swapped_recipes
      t.jsonb :worst_rated_recipes
      t.timestamps
    end
    add_index :creator_plan_stats, %i[creator_plan_id day], unique: true
  end
end
