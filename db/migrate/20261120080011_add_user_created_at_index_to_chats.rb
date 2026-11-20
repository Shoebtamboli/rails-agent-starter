# The sidebar and chat list read a user's chats newest first.
class AddUserCreatedAtIndexToChats < ActiveRecord::Migration[8.1]
  def change
    add_index :chats, [ :user_id, :created_at ]
    remove_index :chats, :user_id # the new index covers lookups by user
  end
end
