class AddThinkToChats < ActiveRecord::Migration[8.1]
  def change
    add_column :chats, :think, :boolean, null: false, default: false
  end
end
