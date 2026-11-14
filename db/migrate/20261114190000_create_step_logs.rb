class CreateStepLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :step_logs, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.date :logged_on, null: false
      t.integer :steps, null: false
      t.string :source, null: false, default: "manual"
      t.timestamps
      t.check_constraint "steps >= 0 AND steps <= 200000", name: "step_logs_steps_check"
      t.check_constraint "source IN ('manual','import')", name: "step_logs_source_check"
    end
    add_index :step_logs, %i[user_id logged_on], unique: true
  end
end
