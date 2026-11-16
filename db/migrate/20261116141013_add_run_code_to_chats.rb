class AddRunCodeToChats < ActiveRecord::Migration[8.1]
  def change
    add_column :chats, :run_code, :boolean, default: false, null: false
  end
end
