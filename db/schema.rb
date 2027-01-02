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

ActiveRecord::Schema[8.1].define(version: 2027_01_02_100000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activity_logs", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.date "performed_on", null: false
    t.string "sport", null: false
    t.integer "minutes", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "performed_on"], name: "index_activity_logs_on_user_id_and_performed_on"
    t.check_constraint "minutes >= 1 AND minutes <= 1440", name: "activity_logs_minutes_check"
  end

  create_table "body_measurements", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.date "measured_on", null: false
    t.decimal "weight_kg", precision: 5, scale: 1
    t.decimal "body_fat_pct", precision: 5, scale: 1
    t.decimal "neck_cm", precision: 5, scale: 1
    t.decimal "shoulders_cm", precision: 5, scale: 1
    t.decimal "chest_cm", precision: 5, scale: 1
    t.decimal "waist_cm", precision: 5, scale: 1
    t.decimal "belly_cm", precision: 5, scale: 1
    t.decimal "hips_cm", precision: 5, scale: 1
    t.decimal "left_arm_cm", precision: 5, scale: 1
    t.decimal "right_arm_cm", precision: 5, scale: 1
    t.decimal "left_thigh_cm", precision: 5, scale: 1
    t.decimal "right_thigh_cm", precision: 5, scale: 1
    t.decimal "left_calf_cm", precision: 5, scale: 1
    t.decimal "right_calf_cm", precision: 5, scale: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "measured_on"], name: "index_body_measurements_on_user_id_and_measured_on", unique: true
    t.check_constraint "belly_cm IS NULL OR belly_cm >= 10::numeric AND belly_cm <= 300::numeric", name: "body_measurements_belly_cm_check"
    t.check_constraint "body_fat_pct IS NULL OR body_fat_pct >= 2::numeric AND body_fat_pct <= 70::numeric", name: "body_measurements_body_fat_pct_check"
    t.check_constraint "chest_cm IS NULL OR chest_cm >= 10::numeric AND chest_cm <= 300::numeric", name: "body_measurements_chest_cm_check"
    t.check_constraint "hips_cm IS NULL OR hips_cm >= 10::numeric AND hips_cm <= 300::numeric", name: "body_measurements_hips_cm_check"
    t.check_constraint "left_arm_cm IS NULL OR left_arm_cm >= 10::numeric AND left_arm_cm <= 300::numeric", name: "body_measurements_left_arm_cm_check"
    t.check_constraint "left_calf_cm IS NULL OR left_calf_cm >= 10::numeric AND left_calf_cm <= 300::numeric", name: "body_measurements_left_calf_cm_check"
    t.check_constraint "left_thigh_cm IS NULL OR left_thigh_cm >= 10::numeric AND left_thigh_cm <= 300::numeric", name: "body_measurements_left_thigh_cm_check"
    t.check_constraint "neck_cm IS NULL OR neck_cm >= 10::numeric AND neck_cm <= 300::numeric", name: "body_measurements_neck_cm_check"
    t.check_constraint "right_arm_cm IS NULL OR right_arm_cm >= 10::numeric AND right_arm_cm <= 300::numeric", name: "body_measurements_right_arm_cm_check"
    t.check_constraint "right_calf_cm IS NULL OR right_calf_cm >= 10::numeric AND right_calf_cm <= 300::numeric", name: "body_measurements_right_calf_cm_check"
    t.check_constraint "right_thigh_cm IS NULL OR right_thigh_cm >= 10::numeric AND right_thigh_cm <= 300::numeric", name: "body_measurements_right_thigh_cm_check"
    t.check_constraint "shoulders_cm IS NULL OR shoulders_cm >= 10::numeric AND shoulders_cm <= 300::numeric", name: "body_measurements_shoulders_cm_check"
    t.check_constraint "waist_cm IS NULL OR waist_cm >= 10::numeric AND waist_cm <= 300::numeric", name: "body_measurements_waist_cm_check"
    t.check_constraint "weight_kg IS NOT NULL OR body_fat_pct IS NOT NULL OR neck_cm IS NOT NULL OR shoulders_cm IS NOT NULL OR chest_cm IS NOT NULL OR waist_cm IS NOT NULL OR belly_cm IS NOT NULL OR hips_cm IS NOT NULL OR left_arm_cm IS NOT NULL OR right_arm_cm IS NOT NULL OR left_thigh_cm IS NOT NULL OR right_thigh_cm IS NOT NULL OR left_calf_cm IS NOT NULL OR right_calf_cm IS NOT NULL", name: "body_measurements_any_value_check"
    t.check_constraint "weight_kg IS NULL OR weight_kg >= 20::numeric AND weight_kg <= 400::numeric", name: "body_measurements_weight_kg_check"
  end

  create_table "challenge_participations", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "challenge_id", null: false
    t.datetime "joined_at", null: false
    t.jsonb "progress", default: {}, null: false
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["challenge_id"], name: "index_challenge_participations_on_challenge_id"
    t.index ["user_id", "challenge_id"], name: "index_challenge_participations_on_user_id_and_challenge_id", unique: true
  end

  create_table "challenges", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "author_id", null: false
    t.string "name", null: false
    t.text "description"
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.jsonb "rules", default: {}, null: false
    t.string "visibility", default: "private", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_challenges_on_author_id"
    t.check_constraint "ends_on >= starts_on", name: "challenges_dates_check"
    t.check_constraint "visibility::text = ANY (ARRAY['private'::character varying, 'public'::character varying]::text[])", name: "challenges_visibility_check"
  end

  create_table "creator_plan_entries", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "creator_plan_id", null: false
    t.uuid "recipe_id", null: false
    t.integer "day_index", null: false
    t.string "meal_type", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_plan_id", "day_index", "meal_type", "position"], name: "index_creator_plan_entries_order"
    t.index ["recipe_id"], name: "index_creator_plan_entries_on_recipe_id"
    t.check_constraint "day_index >= 1 AND day_index <= 28", name: "creator_plan_entries_day_index_check"
    t.check_constraint "meal_type::text = ANY (ARRAY['breakfast'::character varying, 'lunch'::character varying, 'dinner'::character varying, 'snack'::character varying]::text[])", name: "creator_plan_entries_meal_type_check"
  end

  create_table "creator_plan_followings", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "creator_plan_id", null: false
    t.date "started_on", null: false
    t.boolean "share_stats", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_plan_id"], name: "index_creator_plan_followings_on_creator_plan_id"
    t.index ["user_id", "creator_plan_id"], name: "index_creator_plan_followings_on_user_id_and_creator_plan_id", unique: true
  end

  create_table "creator_plan_stats", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "creator_plan_id", null: false
    t.date "day", null: false
    t.boolean "enough_data", default: false, null: false
    t.integer "active_users"
    t.integer "new_users"
    t.integer "dropped_users"
    t.decimal "meals_eaten_pct", precision: 5, scale: 1
    t.jsonb "streak_buckets"
    t.jsonb "weight_change_buckets"
    t.jsonb "top_swapped_recipes"
    t.jsonb "worst_rated_recipes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_plan_id", "day"], name: "index_creator_plan_stats_on_creator_plan_id_and_day", unique: true
    t.check_constraint "enough_data AND active_users >= 5 OR NOT enough_data AND active_users IS NULL AND new_users IS NULL AND dropped_users IS NULL AND meals_eaten_pct IS NULL AND streak_buckets IS NULL AND weight_change_buckets IS NULL AND top_swapped_recipes IS NULL AND worst_rated_recipes IS NULL", name: "creator_plan_stats_k_check"
  end

  create_table "creator_plans", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "author_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "days_count", default: 7, null: false
    t.integer "kcal_base"
    t.string "visibility", default: "private", null: false
    t.decimal "price", precision: 8, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id", "name"], name: "index_creator_plans_on_author_id_and_name", unique: true
    t.index ["author_id"], name: "index_creator_plans_on_author_id"
    t.check_constraint "days_count >= 1 AND days_count <= 28", name: "creator_plans_days_count_check"
    t.check_constraint "visibility::text = ANY (ARRAY['private'::character varying, 'public'::character varying]::text[])", name: "creator_plans_visibility_check"
  end

  create_table "exercise_records", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "exercise_id", null: false
    t.uuid "workout_set_id"
    t.string "kind", null: false
    t.decimal "value", precision: 10, scale: 2, null: false
    t.decimal "previous_value", precision: 10, scale: 2
    t.date "achieved_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_exercise_records_on_exercise_id"
    t.index ["user_id", "exercise_id", "kind"], name: "index_exercise_records_on_user_id_and_exercise_id_and_kind", unique: true
    t.index ["workout_set_id"], name: "index_exercise_records_on_workout_set_id"
    t.check_constraint "kind::text = ANY (ARRAY['max_weight'::character varying, 'max_reps'::character varying, 'max_volume'::character varying, 'best_time'::character varying, 'best_distance'::character varying]::text[])", name: "exercise_records_kind_check"
  end

  create_table "exercises", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "owner_user_id"
    t.string "slug"
    t.citext "name", null: false
    t.string "muscle_group", null: false
    t.string "kind", default: "reps", null: false
    t.string "equipment"
    t.text "instructions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["muscle_group"], name: "index_exercises_on_muscle_group"
    t.index ["name"], name: "index_exercises_on_global_name", unique: true, where: "(owner_user_id IS NULL)"
    t.index ["owner_user_id", "name"], name: "index_exercises_on_owner_and_name", unique: true, where: "(owner_user_id IS NOT NULL)"
    t.index ["slug"], name: "index_exercises_on_slug", unique: true, where: "(slug IS NOT NULL)"
    t.check_constraint "kind::text = ANY (ARRAY['reps'::character varying, 'time'::character varying, 'distance'::character varying]::text[])", name: "exercises_kind_check"
    t.check_constraint "muscle_group::text = ANY (ARRAY['chest'::character varying, 'back'::character varying, 'legs'::character varying, 'shoulders'::character varying, 'arms'::character varying, 'core'::character varying, 'cardio'::character varying, 'full_body'::character varying]::text[])", name: "exercises_muscle_group_check"
  end

  create_table "food_log_entries", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "recipe_id"
    t.uuid "product_id"
    t.date "eaten_on", null: false
    t.string "meal_type", null: false
    t.string "kind", null: false
    t.string "name", null: false
    t.decimal "grams", precision: 9, scale: 2, null: false
    t.decimal "kcal", precision: 8, scale: 1, null: false
    t.decimal "protein", precision: 8, scale: 1, null: false
    t.decimal "fat", precision: 8, scale: 1, null: false
    t.decimal "carbs", precision: 8, scale: 1, null: false
    t.decimal "fiber", precision: 8, scale: 1, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_food_log_entries_on_product_id"
    t.index ["recipe_id"], name: "index_food_log_entries_on_recipe_id"
    t.index ["user_id", "eaten_on"], name: "index_food_log_entries_on_user_id_and_eaten_on"
    t.check_constraint "btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "food_log_entries_name_check"
    t.check_constraint "carbs >= 0::numeric AND carbs <= 100000::numeric", name: "food_log_entries_carbs_check"
    t.check_constraint "fat >= 0::numeric AND fat <= 100000::numeric", name: "food_log_entries_fat_check"
    t.check_constraint "fiber >= 0::numeric AND fiber <= 100000::numeric", name: "food_log_entries_fiber_check"
    t.check_constraint "grams > 0::numeric AND grams <= 100000::numeric", name: "food_log_entries_grams_check"
    t.check_constraint "kcal >= 0::numeric AND kcal <= 100000::numeric", name: "food_log_entries_kcal_check"
    t.check_constraint "kind::text = 'recipe'::text AND product_id IS NULL OR kind::text = 'product'::text AND recipe_id IS NULL OR kind::text = 'cheat'::text AND recipe_id IS NULL AND product_id IS NULL", name: "food_log_entries_kind_links_check"
    t.check_constraint "kind::text = ANY (ARRAY['recipe'::character varying, 'product'::character varying, 'cheat'::character varying]::text[])", name: "food_log_entries_kind_check"
    t.check_constraint "meal_type::text = ANY (ARRAY['breakfast'::character varying, 'lunch'::character varying, 'dinner'::character varying, 'snack'::character varying]::text[])", name: "food_log_entries_meal_type_check"
    t.check_constraint "protein >= 0::numeric AND protein <= 100000::numeric", name: "food_log_entries_protein_check"
  end

  create_table "game_bosses", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.integer "position", null: false
    t.string "name", null: false
    t.string "mode", null: false
    t.boolean "final", default: false, null: false
    t.decimal "from_value", precision: 6, scale: 1, null: false
    t.decimal "to_value", precision: 6, scale: 1, null: false
    t.date "started_on", null: false
    t.date "defeated_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "position"], name: "index_game_bosses_on_user_id_and_position", unique: true
    t.check_constraint "mode::text = ANY (ARRAY['lose'::character varying, 'gain'::character varying, 'maintain'::character varying]::text[])", name: "game_bosses_mode_check"
  end

  create_table "game_events", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "kind", null: false
    t.string "key", null: false
    t.integer "xp", null: false
    t.date "occurred_on", null: false
    t.jsonb "meta", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "key"], name: "index_game_events_on_user_id_and_key", unique: true
    t.index ["user_id", "occurred_on"], name: "index_game_events_on_user_id_and_occurred_on"
    t.check_constraint "xp > 0", name: "game_events_xp_check"
  end

  create_table "meal_plan_entries", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "recipe_id"
    t.uuid "food_log_entry_id"
    t.date "planned_on", null: false
    t.string "meal_type", null: false
    t.integer "position", default: 0, null: false
    t.string "source", default: "manual", null: false
    t.decimal "target_kcal", precision: 8, scale: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "product_id"
    t.decimal "grams", precision: 8, scale: 2
    t.index ["food_log_entry_id"], name: "index_meal_plan_entries_on_food_log_entry_id", unique: true, where: "(food_log_entry_id IS NOT NULL)"
    t.index ["product_id"], name: "index_meal_plan_entries_on_product_id"
    t.index ["recipe_id"], name: "index_meal_plan_entries_on_recipe_id"
    t.index ["user_id", "planned_on"], name: "index_meal_plan_entries_on_user_id_and_planned_on"
    t.check_constraint "(recipe_id IS NULL) <> (product_id IS NULL)", name: "meal_plan_entries_recipe_or_product_check"
    t.check_constraint "\"position\" >= 0 AND \"position\" <= 32767", name: "meal_plan_entries_position_check"
    t.check_constraint "meal_type::text = ANY (ARRAY['breakfast'::character varying, 'lunch'::character varying, 'dinner'::character varying, 'snack'::character varying]::text[])", name: "meal_plan_entries_meal_type_check"
    t.check_constraint "product_id IS NULL AND grams IS NULL OR product_id IS NOT NULL AND grams IS NOT NULL AND grams > 0::numeric AND grams <= 100000::numeric", name: "meal_plan_entries_grams_check"
    t.check_constraint "product_id IS NULL OR target_kcal IS NULL", name: "meal_plan_entries_product_target_check"
    t.check_constraint "source::text = ANY (ARRAY['manual'::character varying, 'creator_plan'::character varying, 'auto'::character varying]::text[])", name: "meal_plan_entries_source_check"
    t.check_constraint "target_kcal IS NULL OR target_kcal > 0::numeric AND target_kcal <= 100000::numeric", name: "meal_plan_entries_target_kcal_check"
  end

  create_table "meal_plan_entry_exclusions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "meal_plan_entry_id", null: false
    t.uuid "recipe_ingredient_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["meal_plan_entry_id", "recipe_ingredient_id"], name: "index_entry_exclusions_on_entry_and_ingredient", unique: true
    t.index ["recipe_ingredient_id"], name: "index_meal_plan_entry_exclusions_on_recipe_ingredient_id"
  end

  create_table "pantry_allocations", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "pantry_item_id", null: false
    t.uuid "meal_plan_entry_id", null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["meal_plan_entry_id", "pantry_item_id"], name: "index_pantry_allocations_on_entry_and_item", unique: true
    t.index ["pantry_item_id"], name: "index_pantry_allocations_on_pantry_item_id"
    t.check_constraint "quantity > 0::numeric AND quantity <= 1000000::numeric", name: "pantry_allocations_quantity_check"
  end

  create_table "pantry_items", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "product_id", null: false
    t.decimal "quantity", precision: 10, scale: 2, default: "0.0", null: false
    t.string "unit", null: false
    t.date "expires_on"
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_pantry_items_on_product_id"
    t.index ["user_id", "product_id", "expires_on"], name: "index_pantry_items_on_user_product_expiry", unique: true, nulls_not_distinct: true
    t.index ["user_id", "product_id"], name: "index_pantry_items_on_user_id_and_product_id"
    t.check_constraint "note IS NULL OR char_length(note::text) <= 500", name: "pantry_items_note_check"
    t.check_constraint "quantity >= 0::numeric AND quantity <= 1000000::numeric", name: "pantry_items_quantity_check"
    t.check_constraint "unit::text = ANY (ARRAY['g'::character varying, 'piece'::character varying]::text[])", name: "pantry_items_unit_check"
  end

  create_table "product_categories", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.citext "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_product_categories_on_name", unique: true
    t.check_constraint "\"position\" >= 0 AND \"position\" <= 32767", name: "product_categories_position_check"
  end

  create_table "product_packages", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "product_id", null: false
    t.citext "name", null: false
    t.decimal "grams", precision: 9, scale: 2, null: false
    t.integer "pieces"
    t.string "store"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "variant_id"
    t.index ["product_id", "name"], name: "index_product_packages_on_product_and_name", unique: true, where: "(variant_id IS NULL)"
    t.index ["product_id"], name: "index_product_packages_on_product_id"
    t.index ["variant_id", "name"], name: "index_product_packages_on_variant_and_name", unique: true, where: "(variant_id IS NOT NULL)"
    t.check_constraint "btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "product_packages_name_check"
    t.check_constraint "grams > 0::numeric AND grams <= 100000::numeric", name: "product_packages_grams_check"
    t.check_constraint "pieces IS NULL OR pieces >= 1 AND pieces <= 10000", name: "product_packages_pieces_check"
    t.check_constraint "store IS NULL OR char_length(store::text) <= 255", name: "product_packages_store_check"
  end

  create_table "product_piece_suggestions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "product_id", null: false
    t.decimal "grams", precision: 8, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_product_piece_suggestions_on_product_id"
    t.index ["user_id", "product_id"], name: "index_product_piece_suggestions_on_user_id_and_product_id", unique: true
    t.check_constraint "grams > 0::numeric AND grams <= 10000::numeric", name: "product_piece_suggestions_grams_check"
  end

  create_table "product_variants", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "product_id", null: false
    t.uuid "owner_user_id"
    t.citext "brand", null: false
    t.citext "name"
    t.string "ean"
    t.decimal "kcal_100g", precision: 7, scale: 2, null: false
    t.decimal "protein_100g", precision: 6, scale: 2, null: false
    t.decimal "fat_100g", precision: 6, scale: 2, null: false
    t.decimal "carbs_100g", precision: 6, scale: 2, null: false
    t.decimal "fiber_100g", precision: 6, scale: 2
    t.decimal "sugars_100g", precision: 6, scale: 2
    t.decimal "saturated_fat_100g", precision: 6, scale: 2
    t.decimal "salt_100g", precision: 6, scale: 2
    t.string "quality", default: "label", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "owner_user_id, product_id, brand, COALESCE(name, ''::citext)", name: "index_product_variants_on_owner_identity", unique: true, where: "(owner_user_id IS NOT NULL)"
    t.index "product_id, brand, COALESCE(name, ''::citext)", name: "index_product_variants_on_global_identity", unique: true, where: "(owner_user_id IS NULL)"
    t.index ["ean"], name: "index_product_variants_on_global_ean", unique: true, where: "((ean IS NOT NULL) AND (owner_user_id IS NULL))"
    t.index ["owner_user_id", "ean"], name: "index_product_variants_on_owner_ean", unique: true, where: "((ean IS NOT NULL) AND (owner_user_id IS NOT NULL))"
    t.index ["product_id"], name: "index_product_variants_on_product_id"
    t.check_constraint "btrim(brand::text) <> ''::text AND char_length(brand::text) <= 255", name: "product_variants_brand_check"
    t.check_constraint "carbs_100g >= 0::numeric AND carbs_100g <= 100::numeric", name: "product_variants_carbs_100g_check"
    t.check_constraint "ean IS NULL OR ean::text ~ '^[0-9]{8,14}$'::text", name: "product_variants_ean_check"
    t.check_constraint "fat_100g >= 0::numeric AND fat_100g <= 100::numeric", name: "product_variants_fat_100g_check"
    t.check_constraint "fiber_100g IS NULL OR fiber_100g >= 0::numeric AND fiber_100g <= 100::numeric", name: "product_variants_fiber_100g_check"
    t.check_constraint "kcal_100g >= 0::numeric AND kcal_100g <= 1000::numeric", name: "product_variants_kcal_100g_check"
    t.check_constraint "name IS NULL OR btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "product_variants_name_check"
    t.check_constraint "protein_100g >= 0::numeric AND protein_100g <= 100::numeric", name: "product_variants_protein_100g_check"
    t.check_constraint "quality::text = ANY (ARRAY['label'::character varying, 'estimate'::character varying]::text[])", name: "product_variants_quality_check"
    t.check_constraint "salt_100g IS NULL OR salt_100g >= 0::numeric AND salt_100g <= 100::numeric", name: "product_variants_salt_100g_check"
    t.check_constraint "saturated_fat_100g IS NULL OR saturated_fat_100g >= 0::numeric AND saturated_fat_100g <= 100::numeric", name: "product_variants_saturated_fat_100g_check"
    t.check_constraint "sugars_100g IS NULL OR sugars_100g >= 0::numeric AND sugars_100g <= 100::numeric", name: "product_variants_sugars_100g_check"
  end

  create_table "products", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "owner_user_id"
    t.uuid "category_id", null: false
    t.citext "name", null: false
    t.decimal "kcal_100g", precision: 7, scale: 2, null: false
    t.decimal "protein_100g", precision: 6, scale: 2, null: false
    t.decimal "fat_100g", precision: 6, scale: 2, null: false
    t.decimal "carbs_100g", precision: 6, scale: 2, null: false
    t.decimal "fiber_100g", precision: 6, scale: 2
    t.decimal "density_g_ml", precision: 6, scale: 3
    t.decimal "grams_per_piece", precision: 8, scale: 2
    t.string "source"
    t.string "quality", default: "estimate", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "counted_in_pieces", default: false, null: false
    t.index ["category_id"], name: "index_products_on_category_id"
    t.index ["name"], name: "index_products_on_global_name", unique: true, where: "(owner_user_id IS NULL)"
    t.index ["owner_user_id", "name"], name: "index_products_on_owner_and_name", unique: true, where: "(owner_user_id IS NOT NULL)"
    t.check_constraint "NOT counted_in_pieces OR grams_per_piece IS NOT NULL", name: "products_counted_in_pieces_check"
    t.check_constraint "carbs_100g >= 0::numeric AND carbs_100g <= 100::numeric", name: "products_carbs_100g_check"
    t.check_constraint "density_g_ml IS NULL OR density_g_ml > 0::numeric AND density_g_ml <= 20::numeric", name: "products_density_g_ml_check"
    t.check_constraint "fat_100g >= 0::numeric AND fat_100g <= 100::numeric", name: "products_fat_100g_check"
    t.check_constraint "fiber_100g IS NULL OR fiber_100g >= 0::numeric AND fiber_100g <= 100::numeric", name: "products_fiber_100g_check"
    t.check_constraint "grams_per_piece IS NULL OR grams_per_piece > 0::numeric AND grams_per_piece <= 10000::numeric", name: "products_grams_per_piece_check"
    t.check_constraint "kcal_100g >= 0::numeric AND kcal_100g <= 1000::numeric", name: "products_kcal_100g_check"
    t.check_constraint "protein_100g >= 0::numeric AND protein_100g <= 100::numeric", name: "products_protein_100g_check"
    t.check_constraint "quality::text = ANY (ARRAY['usda'::character varying, 'estimate'::character varying]::text[])", name: "products_quality_check"
  end

  create_table "recipe_ingredients", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "recipe_id", null: false
    t.uuid "product_id", null: false
    t.integer "position", default: 0, null: false
    t.decimal "grams", precision: 9, scale: 2, null: false
    t.text "original_text"
    t.string "scale_mode", default: "linear", null: false
    t.string "rounding", default: "none", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_recipe_ingredients_on_product_id"
    t.index ["recipe_id", "product_id"], name: "index_recipe_ingredients_on_recipe_id_and_product_id", unique: true
    t.check_constraint "\"position\" >= 0 AND \"position\" <= 32767", name: "recipe_ingredients_position_check"
    t.check_constraint "grams > 0::numeric AND grams <= 100000::numeric", name: "recipe_ingredients_grams_check"
    t.check_constraint "original_text IS NULL OR char_length(original_text) <= 1000", name: "recipe_ingredients_original_text_check"
    t.check_constraint "rounding::text = ANY (ARRAY['none'::character varying, 'whole'::character varying, 'half'::character varying, 'step_5g'::character varying]::text[])", name: "recipe_ingredients_rounding_check"
    t.check_constraint "scale_mode::text = ANY (ARRAY['linear'::character varying, 'fixed'::character varying]::text[])", name: "recipe_ingredients_scale_mode_check"
  end

  create_table "recipe_ratings", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "recipe_id", null: false
    t.integer "score", limit: 2, null: false
    t.string "note", limit: 200
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id"], name: "index_recipe_ratings_on_recipe_id"
    t.index ["user_id", "recipe_id"], name: "index_recipe_ratings_on_user_id_and_recipe_id", unique: true
    t.index ["user_id"], name: "index_recipe_ratings_on_user_id"
    t.check_constraint "score >= '-1'::integer AND score <= 1", name: "recipe_ratings_score_check"
  end

  create_table "recipe_steps", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "recipe_id", null: false
    t.integer "position", null: false
    t.text "body", null: false
    t.integer "minutes"
    t.boolean "hands_on", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id", "position"], name: "index_recipe_steps_on_recipe_id_and_position", unique: true
    t.check_constraint "\"position\" >= 0 AND \"position\" <= 999", name: "recipe_steps_position_check"
    t.check_constraint "btrim(body) <> ''::text AND char_length(body) <= 5000", name: "recipe_steps_body_check"
    t.check_constraint "minutes IS NULL OR minutes >= 0 AND minutes <= 10000", name: "recipe_steps_minutes_check"
  end

  create_table "recipe_tags", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "recipe_id", null: false
    t.citext "tag", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id", "tag"], name: "index_recipe_tags_on_recipe_id_and_tag", unique: true
    t.index ["tag"], name: "index_recipe_tags_on_tag"
    t.check_constraint "btrim(tag::text) <> ''::text AND char_length(tag::text) <= 50", name: "recipe_tags_tag_check"
  end

  create_table "recipes", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "author_id", null: false
    t.citext "name", null: false
    t.string "meal_type", null: false
    t.string "meal_types", default: [], null: false, array: true
    t.integer "batch_servings", default: 1, null: false
    t.integer "prep_minutes"
    t.text "source_text"
    t.string "source"
    t.text "notes"
    t.string "visibility", default: "private", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id", "name"], name: "index_recipes_on_author_id_and_name", unique: true
    t.check_constraint "batch_servings >= 1 AND batch_servings <= 100", name: "recipes_batch_servings_check"
    t.check_constraint "btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "recipes_name_check"
    t.check_constraint "meal_type::text = ANY (ARRAY['breakfast'::character varying, 'lunch'::character varying, 'dinner'::character varying, 'snack'::character varying]::text[])", name: "recipes_meal_type_check"
    t.check_constraint "notes IS NULL OR char_length(notes) <= 20000", name: "recipes_notes_check"
    t.check_constraint "prep_minutes IS NULL OR prep_minutes >= 0 AND prep_minutes <= 10000", name: "recipes_prep_minutes_check"
    t.check_constraint "source IS NULL OR char_length(source::text) <= 255", name: "recipes_source_check"
    t.check_constraint "source_text IS NULL OR char_length(source_text) <= 50000", name: "recipes_source_text_check"
    t.check_constraint "visibility::text = ANY (ARRAY['private'::character varying::text, 'public'::character varying::text, 'plan_only'::character varying::text])", name: "recipes_visibility_check"
    t.check_constraint "meal_types::text[] <@ ARRAY['breakfast'::character varying, 'lunch'::character varying, 'dinner'::character varying, 'snack'::character varying]::text[]", name: "recipes_meal_types_check"
  end

  create_table "sessions", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "shopping_list_item_sources", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "shopping_list_item_id", null: false
    t.uuid "meal_plan_entry_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["meal_plan_entry_id"], name: "index_shopping_list_item_sources_on_meal_plan_entry_id"
    t.index ["shopping_list_item_id", "meal_plan_entry_id"], name: "index_shopping_sources_on_item_and_entry", unique: true
  end

  create_table "shopping_list_items", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "shopping_list_id", null: false
    t.uuid "product_id"
    t.string "name", null: false
    t.decimal "quantity", precision: 10, scale: 2
    t.string "unit", default: "g", null: false
    t.boolean "bought", default: false, null: false
    t.boolean "manual", default: false, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "bought_quantity", precision: 10, scale: 2
    t.date "expires_on"
    t.decimal "stocked_quantity", precision: 10, scale: 2, default: "0.0", null: false
    t.date "stocked_expires_on"
    t.index ["product_id"], name: "index_shopping_list_items_on_product_id"
    t.index ["shopping_list_id"], name: "index_shopping_list_items_on_shopping_list_id"
    t.check_constraint "bought_quantity IS NULL OR bought_quantity >= 0::numeric AND bought_quantity <= 1000000::numeric", name: "shopping_list_items_bought_quantity_check"
    t.check_constraint "btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "shopping_list_items_name_check"
    t.check_constraint "quantity IS NULL OR quantity > 0::numeric AND quantity <= 1000000::numeric", name: "shopping_list_items_quantity_check"
    t.check_constraint "unit::text = ANY (ARRAY['g'::character varying, 'piece'::character varying]::text[])", name: "shopping_list_items_unit_check"
  end

  create_table "shopping_lists", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.date "from_date", null: false
    t.date "to_date", null: false
    t.string "status", default: "open", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_shopping_lists_on_user_id"
    t.check_constraint "btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "shopping_lists_name_check"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying, 'done'::character varying]::text[])", name: "shopping_lists_status_check"
    t.check_constraint "to_date >= from_date", name: "shopping_lists_range_check"
  end

  create_table "step_logs", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.date "logged_on", null: false
    t.integer "steps", null: false
    t.string "source", default: "manual", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "logged_on"], name: "index_step_logs_on_user_id_and_logged_on", unique: true
    t.check_constraint "source::text = ANY (ARRAY['manual'::character varying, 'import'::character varying]::text[])", name: "step_logs_source_check"
    t.check_constraint "steps >= 0 AND steps <= 200000", name: "step_logs_steps_check"
  end

  create_table "supplement_logs", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "supplement_id", null: false
    t.date "taken_on", null: false
    t.decimal "amount", precision: 8, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "slot", default: "morning", null: false
    t.index ["supplement_id", "taken_on", "slot"], name: "index_supplement_logs_on_supplement_day_slot", unique: true
    t.index ["user_id", "taken_on"], name: "index_supplement_logs_on_user_id_and_taken_on"
    t.check_constraint "amount >= 0::numeric", name: "supplement_logs_amount_check"
    t.check_constraint "slot::text = ANY (ARRAY['morning'::character varying, 'noon'::character varying, 'evening'::character varying]::text[])", name: "supplement_logs_slot_check"
  end

  create_table "supplements", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.string "dose"
    t.boolean "active", default: true, null: false
    t.integer "position", default: 0, null: false
    t.decimal "units_per_day", precision: 6, scale: 2, default: "1.0", null: false
    t.decimal "stock", precision: 8, scale: 2
    t.integer "reorder_days", default: 7, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "morning_units", precision: 6, scale: 2, default: "0.0", null: false
    t.decimal "noon_units", precision: 6, scale: 2, default: "0.0", null: false
    t.decimal "evening_units", precision: 6, scale: 2, default: "0.0", null: false
    t.index ["user_id", "name"], name: "index_supplements_on_user_and_name_active", unique: true, where: "active"
    t.index ["user_id"], name: "index_supplements_on_user_id"
    t.check_constraint "btrim(name::text) <> ''::text AND char_length(name::text) <= 255", name: "supplements_name_check"
    t.check_constraint "evening_units >= 0::numeric AND evening_units <= 100::numeric", name: "supplements_evening_units_check"
    t.check_constraint "morning_units >= 0::numeric AND morning_units <= 100::numeric", name: "supplements_morning_units_check"
    t.check_constraint "noon_units >= 0::numeric AND noon_units <= 100::numeric", name: "supplements_noon_units_check"
    t.check_constraint "reorder_days >= 0 AND reorder_days <= 365", name: "supplements_reorder_days_check"
    t.check_constraint "stock IS NULL OR stock >= 0::numeric AND stock <= 100000::numeric", name: "supplements_stock_check"
    t.check_constraint "units_per_day >= 0::numeric AND units_per_day <= 300::numeric", name: "supplements_units_per_day_check"
  end

  create_table "user_achievements", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "slug", null: false
    t.date "earned_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "slug"], name: "index_user_achievements_on_user_id_and_slug", unique: true
    t.check_constraint "btrim(slug::text) <> ''::text AND char_length(slug::text) <= 64", name: "user_achievements_slug_check"
  end

  create_table "user_game_profiles", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.integer "xp_total", default: 0, null: false
    t.integer "level", default: 1, null: false
    t.boolean "sound", default: true, null: false
    t.boolean "vibration", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_user_game_profiles_on_user_id", unique: true
    t.check_constraint "level >= 1 AND level <= 50", name: "user_game_profiles_level_check"
    t.check_constraint "xp_total >= 0", name: "user_game_profiles_xp_check"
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
    t.decimal "waist_goal_cm", precision: 5, scale: 1
    t.decimal "belly_goal_cm", precision: 5, scale: 1
    t.integer "height_cm"
    t.integer "birth_year"
    t.string "sex", default: "unspecified", null: false
    t.string "goal_mode"
    t.integer "training_days", default: [], null: false, array: true
    t.check_constraint "belly_goal_cm IS NULL OR belly_goal_cm >= 10::numeric AND belly_goal_cm <= 300::numeric", name: "user_goals_belly_goal_cm_check"
    t.check_constraint "birth_year IS NULL OR birth_year >= 1900 AND birth_year <= 2100", name: "user_goals_birth_year_check"
    t.check_constraint "calorie_goal >= 1 AND calorie_goal <= 20000", name: "user_goals_calorie_goal_check"
    t.check_constraint "carbs_goal_g IS NULL OR carbs_goal_g >= 0 AND carbs_goal_g <= 2000", name: "user_goals_carbs_goal_g_check"
    t.check_constraint "fat_goal_g IS NULL OR fat_goal_g >= 0 AND fat_goal_g <= 1000", name: "user_goals_fat_goal_g_check"
    t.check_constraint "goal_mode IS NULL OR goal_mode::text = ANY (ARRAY['lose'::character varying, 'lose_fast'::character varying, 'maintain'::character varying, 'gain'::character varying]::text[])", name: "user_goals_goal_mode_check"
    t.check_constraint "height_cm IS NULL OR height_cm >= 80 AND height_cm <= 250", name: "user_goals_height_cm_check"
    t.check_constraint "protein_goal_g >= 0 AND protein_goal_g <= 1000", name: "user_goals_protein_goal_g_check"
    t.check_constraint "sex::text = ANY (ARRAY['male'::character varying, 'female'::character varying, 'unspecified'::character varying]::text[])", name: "user_goals_sex_check"
    t.check_constraint "steps_goal >= 0 AND steps_goal <= 200000", name: "user_goals_steps_goal_check"
    t.check_constraint "waist_goal_cm IS NULL OR waist_goal_cm >= 10::numeric AND waist_goal_cm <= 300::numeric", name: "user_goals_waist_goal_cm_check"
    t.check_constraint "weight_goal_kg IS NULL OR weight_goal_kg > 0::numeric AND weight_goal_kg < 1000::numeric", name: "user_goals_weight_goal_kg_check"
  end

  create_table "user_modules", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_user_modules_on_user_id_and_name", unique: true
  end

  create_table "users", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.citext "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "display_name", default: "", null: false
    t.string "role", default: "user", null: false
    t.string "time_zone", default: "Europe/Warsaw", null: false
    t.datetime "onboarded_at"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "role::text = ANY (ARRAY['user'::character varying, 'creator'::character varying, 'admin'::character varying]::text[])", name: "users_role_check"
  end

  create_table "workout_sets", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "workout_id", null: false
    t.uuid "exercise_id", null: false
    t.integer "position", null: false
    t.integer "set_number", null: false
    t.decimal "weight_kg", precision: 6, scale: 2
    t.integer "reps"
    t.integer "seconds"
    t.integer "distance_m"
    t.boolean "completed", default: false, null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_workout_sets_on_exercise_id"
    t.index ["workout_id", "position", "set_number"], name: "index_workout_sets_on_workout_id_and_position_and_set_number"
    t.check_constraint "distance_m IS NULL OR distance_m >= 0 AND distance_m <= 1000000", name: "workout_sets_distance_check"
    t.check_constraint "reps IS NULL OR reps >= 0 AND reps <= 1000", name: "workout_sets_reps_check"
    t.check_constraint "seconds IS NULL OR seconds >= 0 AND seconds <= 86400", name: "workout_sets_seconds_check"
    t.check_constraint "weight_kg IS NULL OR weight_kg >= 0::numeric AND weight_kg <= 1000::numeric", name: "workout_sets_weight_check"
  end

  create_table "workout_template_exercises", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "workout_template_id", null: false
    t.uuid "exercise_id", null: false
    t.integer "position", null: false
    t.integer "target_sets", default: 3, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_workout_template_exercises_on_exercise_id"
    t.index ["workout_template_id", "position"], name: "idx_on_workout_template_id_position_db27945069"
    t.check_constraint "target_sets >= 1 AND target_sets <= 20", name: "workout_template_exercises_sets_check"
  end

  create_table "workout_templates", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_workout_templates_on_user_id"
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 60", name: "workout_templates_name_check"
  end

  create_table "workouts", id: :uuid, default: -> { "uuidv7()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "activity_log_id"
    t.date "performed_on", null: false
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "workout_template_id"
    t.index ["user_id", "performed_on"], name: "index_workouts_on_user_id_and_performed_on"
    t.index ["user_id"], name: "index_workouts_one_open_per_user", unique: true, where: "(finished_at IS NULL)"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activity_logs", "users", on_delete: :cascade
  add_foreign_key "body_measurements", "users", on_delete: :cascade
  add_foreign_key "challenge_participations", "challenges", on_delete: :cascade
  add_foreign_key "challenge_participations", "users", on_delete: :cascade
  add_foreign_key "challenges", "users", column: "author_id", on_delete: :cascade
  add_foreign_key "creator_plan_entries", "creator_plans", on_delete: :cascade
  add_foreign_key "creator_plan_entries", "recipes", on_delete: :cascade
  add_foreign_key "creator_plan_followings", "creator_plans", on_delete: :cascade
  add_foreign_key "creator_plan_followings", "users", on_delete: :cascade
  add_foreign_key "creator_plan_stats", "creator_plans", on_delete: :cascade
  add_foreign_key "creator_plans", "users", column: "author_id", on_delete: :cascade
  add_foreign_key "exercise_records", "exercises", on_delete: :cascade
  add_foreign_key "exercise_records", "users", on_delete: :cascade
  add_foreign_key "exercise_records", "workout_sets", on_delete: :nullify
  add_foreign_key "exercises", "users", column: "owner_user_id", on_delete: :cascade
  add_foreign_key "food_log_entries", "products", on_delete: :nullify
  add_foreign_key "food_log_entries", "recipes", on_delete: :nullify
  add_foreign_key "food_log_entries", "users", on_delete: :cascade
  add_foreign_key "game_bosses", "users", on_delete: :cascade
  add_foreign_key "game_events", "users", on_delete: :cascade
  add_foreign_key "meal_plan_entries", "food_log_entries", on_delete: :nullify
  add_foreign_key "meal_plan_entries", "products", on_delete: :cascade
  add_foreign_key "meal_plan_entries", "recipes", on_delete: :cascade
  add_foreign_key "meal_plan_entries", "users", on_delete: :cascade
  add_foreign_key "meal_plan_entry_exclusions", "meal_plan_entries", on_delete: :cascade
  add_foreign_key "meal_plan_entry_exclusions", "recipe_ingredients", on_delete: :cascade
  add_foreign_key "pantry_allocations", "meal_plan_entries", on_delete: :cascade
  add_foreign_key "pantry_allocations", "pantry_items", on_delete: :cascade
  add_foreign_key "pantry_items", "products", on_delete: :cascade
  add_foreign_key "pantry_items", "users", on_delete: :cascade
  add_foreign_key "product_packages", "product_variants", column: "variant_id", on_delete: :cascade
  add_foreign_key "product_packages", "products", on_delete: :cascade
  add_foreign_key "product_piece_suggestions", "products", on_delete: :cascade
  add_foreign_key "product_piece_suggestions", "users", on_delete: :cascade
  add_foreign_key "product_variants", "products", on_delete: :cascade
  add_foreign_key "product_variants", "users", column: "owner_user_id", on_delete: :cascade
  add_foreign_key "products", "product_categories", column: "category_id"
  add_foreign_key "products", "users", column: "owner_user_id", on_delete: :cascade
  add_foreign_key "recipe_ingredients", "products", deferrable: :deferred
  add_foreign_key "recipe_ingredients", "recipes", on_delete: :cascade
  add_foreign_key "recipe_ratings", "recipes", on_delete: :cascade
  add_foreign_key "recipe_ratings", "users", on_delete: :cascade
  add_foreign_key "recipe_steps", "recipes", on_delete: :cascade
  add_foreign_key "recipe_tags", "recipes", on_delete: :cascade
  add_foreign_key "recipes", "users", column: "author_id", on_delete: :cascade
  add_foreign_key "sessions", "users", on_delete: :cascade
  add_foreign_key "shopping_list_item_sources", "meal_plan_entries", on_delete: :cascade
  add_foreign_key "shopping_list_item_sources", "shopping_list_items", on_delete: :cascade
  add_foreign_key "shopping_list_items", "products", on_delete: :nullify
  add_foreign_key "shopping_list_items", "shopping_lists", on_delete: :cascade
  add_foreign_key "shopping_lists", "users", on_delete: :cascade
  add_foreign_key "step_logs", "users", on_delete: :cascade
  add_foreign_key "supplement_logs", "supplements", on_delete: :cascade
  add_foreign_key "supplement_logs", "users", on_delete: :cascade
  add_foreign_key "supplements", "users", on_delete: :cascade
  add_foreign_key "user_achievements", "users", on_delete: :cascade
  add_foreign_key "user_game_profiles", "users", on_delete: :cascade
  add_foreign_key "user_goals", "users", on_delete: :cascade
  add_foreign_key "user_modules", "users", on_delete: :cascade
  add_foreign_key "workout_sets", "exercises", on_delete: :cascade
  add_foreign_key "workout_sets", "workouts", on_delete: :cascade
  add_foreign_key "workout_template_exercises", "exercises", on_delete: :cascade
  add_foreign_key "workout_template_exercises", "workout_templates", on_delete: :cascade
  add_foreign_key "workout_templates", "users", on_delete: :cascade
  add_foreign_key "workouts", "activity_logs", on_delete: :nullify
  add_foreign_key "workouts", "users", on_delete: :cascade
  add_foreign_key "workouts", "workout_templates", on_delete: :nullify
end
