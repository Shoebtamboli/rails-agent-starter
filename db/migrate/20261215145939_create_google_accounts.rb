class CreateGoogleAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :google_accounts do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :email, null: false
      t.text :access_token, null: false
      t.text :refresh_token
      t.datetime :expires_at, null: false
      t.string :scope
      t.timestamps
    end

    add_column :chats, :google_drive, :boolean, null: false, default: false
  end
end
