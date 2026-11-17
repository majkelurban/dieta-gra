class RemoveRedundantSupplementLogsUserIndex < ActiveRecord::Migration[8.1]
  def change
    # [user_id, taken_on] (added earlier) serves every lookup by user_id alone.
    remove_index :supplement_logs, :user_id, name: "index_supplement_logs_on_user_id"
  end
end
