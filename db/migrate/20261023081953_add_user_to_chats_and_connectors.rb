class AddUserToChatsAndConnectors < ActiveRecord::Migration[8.1]
  def change
    add_reference :chats, :user, null: false, foreign_key: true
    add_reference :connectors, :user, null: false, foreign_key: true
    add_index :connectors, %i[user_id name], unique: true
  end
end
