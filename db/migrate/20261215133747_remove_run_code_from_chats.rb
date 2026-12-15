# Code execution is no longer a per-chat switch: every chat can run code where the host allows it.
class RemoveRunCodeFromChats < ActiveRecord::Migration[8.1]
  def change
    remove_column :chats, :run_code, :boolean, default: false, null: false
  end
end
