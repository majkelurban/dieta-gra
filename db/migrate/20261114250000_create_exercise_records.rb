class CreateExerciseRecords < ActiveRecord::Migration[8.1]
  def change
    create_table :exercise_records, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :exercise, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: true
      t.references :workout_set, type: :uuid, foreign_key: { on_delete: :nullify }, index: true
      t.string :kind, null: false
      t.decimal :value, precision: 10, scale: 2, null: false
      t.decimal :previous_value, precision: 10, scale: 2
      t.date :achieved_on, null: false
      t.timestamps
      t.check_constraint "kind IN ('max_weight','max_reps','max_volume','best_time','best_distance')", name: "exercise_records_kind_check"
    end
    add_index :exercise_records, %i[user_id exercise_id kind], unique: true
  end
end
