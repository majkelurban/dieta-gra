# Every supplement has three daily slots (morning, noon, evening) with 0..n units each. `units_per_day` stays as the
# sum of the slots (kept in sync by the model), `time_of_day` goes away. Logs get a `slot`, so each slot is ticked alone.
class SupplementsThreeTimeSlots < ActiveRecord::Migration[8.1]
  SLOTS = %w[morning noon evening].freeze

  def up
    SLOTS.each { |s| add_column :supplements, "#{s}_units", :decimal, precision: 6, scale: 2, default: 0, null: false }
    execute <<~SQL.squish
      UPDATE supplements SET
        morning_units = CASE WHEN time_of_day IN ('morning', 'any') THEN units_per_day ELSE 0 END,
        noon_units = CASE WHEN time_of_day = 'noon' THEN units_per_day ELSE 0 END,
        evening_units = CASE WHEN time_of_day = 'evening' THEN units_per_day ELSE 0 END
    SQL
    SLOTS.each { |s| add_check_constraint :supplements, "#{s}_units >= 0 AND #{s}_units <= 100", name: "supplements_#{s}_units_check" }

    remove_check_constraint :supplements, name: "supplements_units_per_day_check"
    add_check_constraint :supplements, "units_per_day >= 0 AND units_per_day <= 300", name: "supplements_units_per_day_check"
    remove_check_constraint :supplements, name: "supplements_time_of_day_check"

    add_column :supplement_logs, :slot, :string, default: "morning", null: false
    execute <<~SQL.squish
      UPDATE supplement_logs l SET slot = CASE WHEN s.time_of_day IN ('noon', 'evening') THEN s.time_of_day ELSE 'morning' END
      FROM supplements s WHERE s.id = l.supplement_id
    SQL
    add_check_constraint :supplement_logs, "slot IN ('morning', 'noon', 'evening')", name: "supplement_logs_slot_check"
    remove_index :supplement_logs, name: "index_supplement_logs_on_supplement_id_and_taken_on"
    add_index :supplement_logs, %i[supplement_id taken_on slot], unique: true, name: "index_supplement_logs_on_supplement_day_slot"

    remove_column :supplements, :time_of_day
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
