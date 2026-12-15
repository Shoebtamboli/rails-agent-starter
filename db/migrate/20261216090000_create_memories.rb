class CreateMemories < ActiveRecord::Migration[8.1]
  def change
    create_table :memories do |t|
      t.references :user, null: false, foreign_key: true
      t.string :content, null: false
      t.timestamps
    end

    add_column :users, :memory_enabled, :boolean, null: false, default: false
  end
end
