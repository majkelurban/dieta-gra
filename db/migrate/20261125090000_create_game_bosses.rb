class CreateGameBosses < ActiveRecord::Migration[8.1]
  def change
    # One boss of the user's current goal. A boss is defeated once the best value reaches `to_value`; defeated bosses stay defeated
    # (no penalties, a goal change only rebuilds the ones still alive).
    create_table :game_bosses, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.integer :position, null: false
      t.string :name, null: false
      t.string :mode, null: false
      t.boolean :final, null: false, default: false
      t.decimal :from_value, null: false, precision: 6, scale: 1
      t.decimal :to_value, null: false, precision: 6, scale: 1
      t.date :started_on, null: false
      t.date :defeated_on
      t.timestamps
      t.check_constraint "mode IN ('lose', 'gain')", name: "game_bosses_mode_check"
    end
    add_index :game_bosses, %i[user_id position], unique: true
  end
end
