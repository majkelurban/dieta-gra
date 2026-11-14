class CreateWorkoutTemplates < ActiveRecord::Migration[8.1]
  def change
    create_table :workout_templates, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: true
      t.string :name, null: false
      t.timestamps
      t.check_constraint "char_length(name) BETWEEN 1 AND 60", name: "workout_templates_name_check"
    end
    create_table :workout_template_exercises, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :workout_template, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.references :exercise, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: true
      t.integer :position, null: false
      t.integer :target_sets, null: false, default: 3
      t.timestamps
      t.check_constraint "target_sets BETWEEN 1 AND 20", name: "workout_template_exercises_sets_check"
    end
    add_index :workout_template_exercises, %i[workout_template_id position]
    add_reference :workouts, :workout_template, type: :uuid, foreign_key: { on_delete: :nullify }, index: false
  end
end
