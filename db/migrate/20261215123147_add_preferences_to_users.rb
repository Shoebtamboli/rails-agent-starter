class AddPreferencesToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :default_model, :string
    add_column :users, :default_mode, :string
    add_column :users, :custom_instructions, :text
  end
end
