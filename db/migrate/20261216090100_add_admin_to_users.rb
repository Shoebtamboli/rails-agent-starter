class AddAdminToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :admin, :boolean, null: false, default: false
    add_column :users, :budget_override, :decimal, precision: 10, scale: 2 # blank: monthly_budget in config/llm.yml
  end
end
