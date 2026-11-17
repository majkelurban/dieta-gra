class IndexSupplementLogsByUserDayAndCascadeSessions < ActiveRecord::Migration[8.1]
  def change
    # The day view asks "what did this user take on this day", which the [supplement_id, taken_on] index cannot serve.
    add_index :supplement_logs, [ :user_id, :taken_on ], name: "index_supplement_logs_on_user_id_and_taken_on"
    # Deleting a user must clear their sessions instead of failing on the FK.
    remove_foreign_key :sessions, :users
    add_foreign_key :sessions, :users, on_delete: :cascade
  end
end
