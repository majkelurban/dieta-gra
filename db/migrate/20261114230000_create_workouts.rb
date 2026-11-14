class CreateWorkouts < ActiveRecord::Migration[8.1]
  def change
    create_table :workouts, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :activity_log, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
      t.date :performed_on, null: false
      t.datetime :started_at, null: false
      t.datetime :finished_at
      t.timestamps
    end
    add_index :workouts, %i[user_id performed_on]
    add_index :workouts, :user_id, unique: true, where: "finished_at IS NULL", name: "index_workouts_one_open_per_user"

    create_table :workout_sets, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :workout, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :exercise, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: true
      t.integer :position, null: false
      t.integer :set_number, null: false
      t.decimal :weight_kg, precision: 6, scale: 2
      t.integer :reps
      t.integer :seconds
      t.integer :distance_m
      t.boolean :completed, null: false, default: false
      t.datetime :completed_at
      t.timestamps
      t.check_constraint "weight_kg IS NULL OR (weight_kg >= 0 AND weight_kg <= 1000)", name: "workout_sets_weight_check"
      t.check_constraint "reps IS NULL OR (reps >= 0 AND reps <= 1000)", name: "workout_sets_reps_check"
      t.check_constraint "seconds IS NULL OR (seconds >= 0 AND seconds <= 86400)", name: "workout_sets_seconds_check"
      t.check_constraint "distance_m IS NULL OR (distance_m >= 0 AND distance_m <= 1000000)", name: "workout_sets_distance_check"
    end
    add_index :workout_sets, %i[workout_id position set_number]
  end
end
