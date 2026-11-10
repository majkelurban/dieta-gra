class AddProfileToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :display_name, :string, null: false, default: ""
    add_column :users, :role, :string, null: false, default: "user"
    add_column :users, :time_zone, :string, null: false, default: "Europe/Warsaw"
    add_check_constraint :users, "role IN ('user', 'creator', 'admin')", name: "users_role_check"
  end
end
