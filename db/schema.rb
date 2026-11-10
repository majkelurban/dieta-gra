# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_10_204242) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"

  create_table "sessions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "user_goals", primary_key: "user_id", id: :uuid, default: nil, force: :cascade do |t|
    t.integer "calorie_goal", default: 2000, null: false
    t.integer "protein_goal_g", default: 130, null: false
    t.integer "fat_goal_g"
    t.integer "carbs_goal_g"
    t.integer "steps_goal", default: 7000, null: false
    t.decimal "weight_goal_kg", precision: 5, scale: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "calorie_goal >= 1 AND calorie_goal <= 20000", name: "user_goals_calorie_goal_check"
    t.check_constraint "carbs_goal_g IS NULL OR carbs_goal_g >= 0 AND carbs_goal_g <= 2000", name: "user_goals_carbs_goal_g_check"
    t.check_constraint "fat_goal_g IS NULL OR fat_goal_g >= 0 AND fat_goal_g <= 1000", name: "user_goals_fat_goal_g_check"
    t.check_constraint "protein_goal_g >= 0 AND protein_goal_g <= 1000", name: "user_goals_protein_goal_g_check"
    t.check_constraint "steps_goal >= 0 AND steps_goal <= 200000", name: "user_goals_steps_goal_check"
    t.check_constraint "weight_goal_kg IS NULL OR weight_goal_kg > 0::numeric AND weight_goal_kg < 1000::numeric", name: "user_goals_weight_goal_kg_check"
  end

  create_table "user_modules", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_user_modules_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_user_modules_on_user_id"
  end

  create_table "users", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.citext "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "display_name", default: "", null: false
    t.string "role", default: "user", null: false
    t.string "time_zone", default: "Europe/Warsaw", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "role::text = ANY (ARRAY['user'::character varying, 'creator'::character varying, 'admin'::character varying]::text[])", name: "users_role_check"
  end

  add_foreign_key "sessions", "users"
  add_foreign_key "user_goals", "users", on_delete: :cascade
  add_foreign_key "user_modules", "users", on_delete: :cascade
end
