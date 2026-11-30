class AddOnboardedAtToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :onboarded_at, :datetime
    # Accounts that exist today already have their data; only new accounts see the survey.
    execute "UPDATE users SET onboarded_at = NOW()"
  end

  def down
    remove_column :users, :onboarded_at
  end
end
