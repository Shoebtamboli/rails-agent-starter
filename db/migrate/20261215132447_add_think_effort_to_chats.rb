class AddThinkEffortToChats < ActiveRecord::Migration[8.1]
  def change
    add_column :chats, :think_effort, :string
  end
end
