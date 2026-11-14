class CreateExercises < ActiveRecord::Migration[8.1]
  def change
    create_table :exercises, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :owner_user, type: :uuid, foreign_key: { to_table: :users, on_delete: :cascade }, index: false
      t.string :slug
      t.citext :name, null: false
      t.string :muscle_group, null: false
      t.string :kind, null: false, default: "reps"
      t.string :equipment
      t.text :instructions
      t.timestamps
      t.check_constraint "muscle_group IN ('chest','back','legs','shoulders','arms','core','cardio','full_body')", name: "exercises_muscle_group_check"
      t.check_constraint "kind IN ('reps','time','distance')", name: "exercises_kind_check"
    end
    add_index :exercises, :name, unique: true, where: "owner_user_id IS NULL", name: "index_exercises_on_global_name"
    add_index :exercises, %i[owner_user_id name], unique: true, where: "owner_user_id IS NOT NULL", name: "index_exercises_on_owner_and_name"
    add_index :exercises, :slug, unique: true, where: "slug IS NOT NULL", name: "index_exercises_on_slug"
    add_index :exercises, :muscle_group
  end
end
