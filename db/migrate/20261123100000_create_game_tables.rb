class CreateGameTables < ActiveRecord::Migration[8.1]
  def change
    # One row per thing that earned XP. `key` makes awarding idempotent ("food:<id>", "steps:<date>"): the same thing never pays
    # twice and undoing it deletes the row. `kind` is validated in the model (new kinds arrive with quests, chests).
    create_table :game_events, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.string :kind, null: false
      t.string :key, null: false
      t.integer :xp, null: false
      t.date :occurred_on, null: false
      t.jsonb :meta, null: false, default: {}
      t.timestamps
      t.check_constraint "xp > 0", name: "game_events_xp_check"
    end
    add_index :game_events, %i[user_id key], unique: true
    add_index :game_events, %i[user_id occurred_on]

    # Cache of the sum of game_events (Game::Recalculate), plus the feedback switches.
    create_table :user_game_profiles, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.integer :xp_total, null: false, default: 0
      t.integer :level, null: false, default: 1
      t.boolean :sound, null: false, default: true
      t.boolean :vibration, null: false, default: true
      t.timestamps
      t.check_constraint "xp_total >= 0", name: "user_game_profiles_xp_check"
      t.check_constraint "level BETWEEN 1 AND 50", name: "user_game_profiles_level_check"
    end
  end
end
