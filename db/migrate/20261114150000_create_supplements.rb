class CreateSupplements < ActiveRecord::Migration[8.1]
  def change
    create_table :supplements, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :dose
      t.string :time_of_day, null: false, default: "any"
      t.boolean :active, null: false, default: true
      t.integer :position, null: false, default: 0
      t.decimal :units_per_day, precision: 6, scale: 2, null: false, default: 1
      t.decimal :stock, precision: 8, scale: 2
      t.integer :reorder_days, null: false, default: 7
      t.timestamps
      t.check_constraint "time_of_day IN ('morning','noon','evening','any')", name: "supplements_time_of_day_check"
      t.check_constraint "btrim(name) <> '' AND char_length(name) <= 255", name: "supplements_name_check"
      t.check_constraint "units_per_day > 0 AND units_per_day <= 100", name: "supplements_units_per_day_check"
      t.check_constraint "stock IS NULL OR (stock >= 0 AND stock <= 100000)", name: "supplements_stock_check"
      t.check_constraint "reorder_days >= 0 AND reorder_days <= 365", name: "supplements_reorder_days_check"
    end
    add_index :supplements, %i[user_id name], unique: true, where: "active", name: "index_supplements_on_user_and_name_active"

    create_table :supplement_logs, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.references :supplement, null: false, type: :uuid, foreign_key: { on_delete: :cascade }, index: false
      t.date :taken_on, null: false
      t.decimal :amount, precision: 8, scale: 2, null: false, default: 0
      t.timestamps
      t.check_constraint "amount >= 0", name: "supplement_logs_amount_check"
    end
    add_index :supplement_logs, %i[supplement_id taken_on], unique: true
  end
end
