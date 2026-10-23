class AddWebSearchToChats < ActiveRecord::Migration[8.1]
  def change
    add_column :chats, :web_search, :boolean, null: false, default: false
  end
end
