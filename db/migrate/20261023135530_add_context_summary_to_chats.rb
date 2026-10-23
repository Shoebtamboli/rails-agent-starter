class AddContextSummaryToChats < ActiveRecord::Migration[8.1]
  def change
    add_column :chats, :context_summary, :text
    add_column :chats, :summarized_through_id, :integer
  end
end
