class AddEmailVerifiedToUsers < ActiveRecord::Migration[8.1]
  # True by default, so existing accounts and ones made in the console can sign in. Only sign-up sets it to false.
  def change
    add_column :users, :email_verified, :boolean, null: false, default: true
  end
end
