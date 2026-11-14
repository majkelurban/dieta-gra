class CreateActivityLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :activity_logs, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.date :performed_on, null: false
      t.string :sport, null: false
      t.integer :minutes, null: false
      t.timestamps
      t.check_constraint "minutes >= 1 AND minutes <= 1440", name: "activity_logs_minutes_check"
    end
    add_index :activity_logs, %i[user_id performed_on]
  end
end
