class AddSettingsToChats < ActiveRecord::Migration[8.1]
  def change
    add_column :chats, :mode, :string, null: false, default: "auto"
    add_column :chats, :skill_names, :json, null: false, default: []
    add_column :chats, :connector_ids, :json, null: false, default: []
  end
end
