class CreateBodyMeasurements < ActiveRecord::Migration[8.1]
  def change
    create_table :body_measurements, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.date :measured_on, null: false
      t.decimal :weight_kg, precision: 5, scale: 1
      t.decimal :body_fat_pct, precision: 5, scale: 1
      t.decimal :neck_cm, precision: 5, scale: 1
      t.decimal :shoulders_cm, precision: 5, scale: 1
      t.decimal :chest_cm, precision: 5, scale: 1
      t.decimal :waist_cm, precision: 5, scale: 1
      t.decimal :belly_cm, precision: 5, scale: 1
      t.decimal :hips_cm, precision: 5, scale: 1
      t.decimal :left_arm_cm, precision: 5, scale: 1
      t.decimal :right_arm_cm, precision: 5, scale: 1
      t.decimal :left_thigh_cm, precision: 5, scale: 1
      t.decimal :right_thigh_cm, precision: 5, scale: 1
      t.decimal :left_calf_cm, precision: 5, scale: 1
      t.decimal :right_calf_cm, precision: 5, scale: 1
      t.timestamps
      t.check_constraint "weight_kg IS NULL OR (weight_kg >= 20 AND weight_kg <= 400)", name: "body_measurements_weight_kg_check"
      t.check_constraint "body_fat_pct IS NULL OR (body_fat_pct >= 2 AND body_fat_pct <= 70)", name: "body_measurements_body_fat_pct_check"
      t.check_constraint "neck_cm IS NULL OR (neck_cm >= 10 AND neck_cm <= 300)", name: "body_measurements_neck_cm_check"
      t.check_constraint "shoulders_cm IS NULL OR (shoulders_cm >= 10 AND shoulders_cm <= 300)", name: "body_measurements_shoulders_cm_check"
      t.check_constraint "chest_cm IS NULL OR (chest_cm >= 10 AND chest_cm <= 300)", name: "body_measurements_chest_cm_check"
      t.check_constraint "waist_cm IS NULL OR (waist_cm >= 10 AND waist_cm <= 300)", name: "body_measurements_waist_cm_check"
      t.check_constraint "belly_cm IS NULL OR (belly_cm >= 10 AND belly_cm <= 300)", name: "body_measurements_belly_cm_check"
      t.check_constraint "hips_cm IS NULL OR (hips_cm >= 10 AND hips_cm <= 300)", name: "body_measurements_hips_cm_check"
      t.check_constraint "left_arm_cm IS NULL OR (left_arm_cm >= 10 AND left_arm_cm <= 300)", name: "body_measurements_left_arm_cm_check"
      t.check_constraint "right_arm_cm IS NULL OR (right_arm_cm >= 10 AND right_arm_cm <= 300)", name: "body_measurements_right_arm_cm_check"
      t.check_constraint "left_thigh_cm IS NULL OR (left_thigh_cm >= 10 AND left_thigh_cm <= 300)", name: "body_measurements_left_thigh_cm_check"
      t.check_constraint "right_thigh_cm IS NULL OR (right_thigh_cm >= 10 AND right_thigh_cm <= 300)", name: "body_measurements_right_thigh_cm_check"
      t.check_constraint "left_calf_cm IS NULL OR (left_calf_cm >= 10 AND left_calf_cm <= 300)", name: "body_measurements_left_calf_cm_check"
      t.check_constraint "right_calf_cm IS NULL OR (right_calf_cm >= 10 AND right_calf_cm <= 300)", name: "body_measurements_right_calf_cm_check"
      t.check_constraint "weight_kg IS NOT NULL OR body_fat_pct IS NOT NULL OR neck_cm IS NOT NULL OR shoulders_cm IS NOT NULL OR chest_cm IS NOT NULL OR waist_cm IS NOT NULL OR belly_cm IS NOT NULL OR hips_cm IS NOT NULL OR left_arm_cm IS NOT NULL OR right_arm_cm IS NOT NULL OR left_thigh_cm IS NOT NULL OR right_thigh_cm IS NOT NULL OR left_calf_cm IS NOT NULL OR right_calf_cm IS NOT NULL", name: "body_measurements_any_value_check"
    end
    add_index :body_measurements, %i[user_id measured_on], unique: true

    add_column :user_goals, :waist_goal_cm, :decimal, precision: 5, scale: 1
    add_column :user_goals, :belly_goal_cm, :decimal, precision: 5, scale: 1
    add_check_constraint :user_goals, "waist_goal_cm IS NULL OR (waist_goal_cm >= 10 AND waist_goal_cm <= 300)", name: "user_goals_waist_goal_cm_check"
    add_check_constraint :user_goals, "belly_goal_cm IS NULL OR (belly_goal_cm >= 10 AND belly_goal_cm <= 300)", name: "user_goals_belly_goal_cm_check"
  end
end
