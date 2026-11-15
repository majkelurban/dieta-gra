class CreateChallenges < ActiveRecord::Migration[8.1]
  def change
    create_table :challenges, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :author, null: false, type: :uuid, foreign_key: { to_table: :users, on_delete: :cascade }
      t.string :name, null: false
      t.text :description
      t.date :starts_on, null: false
      t.date :ends_on, null: false
      t.jsonb :rules, null: false, default: {}
      t.string :visibility, null: false, default: "private"
      t.timestamps
      t.check_constraint "ends_on >= starts_on", name: "challenges_dates_check"
      t.check_constraint "visibility IN ('private', 'public')", name: "challenges_visibility_check"
    end

    create_table :challenge_participations, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :challenge, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.datetime :joined_at, null: false
      t.jsonb :progress, null: false, default: {}
      t.datetime :finished_at
      t.timestamps
    end
    add_index :challenge_participations, %i[user_id challenge_id], unique: true
  end
end
