class CreateUserModules < ActiveRecord::Migration[8.1]
  def change
    create_table :user_modules, id: :uuid, default: -> { "uuidv7()" } do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      t.string :name, null: false
      t.boolean :enabled, null: false, default: true

      t.timestamps
    end
    add_index :user_modules, %i[user_id name], unique: true
  end
end
