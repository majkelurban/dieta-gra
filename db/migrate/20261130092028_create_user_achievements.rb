class CreateUserAchievements < ActiveRecord::Migration[8.1]
  def change
    create_table :user_achievements, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      t.string :slug, null: false
      t.date :earned_on, null: false

      t.timestamps

      t.index %i[user_id slug], unique: true
      t.check_constraint "btrim(slug::text) <> '' AND char_length(slug::text) <= 64", name: "user_achievements_slug_check"
    end
  end
end
