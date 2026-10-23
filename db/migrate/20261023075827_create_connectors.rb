class CreateConnectors < ActiveRecord::Migration[8.1]
  def change
    create_table :connectors do |t|
      t.string :name, null: false
      t.string :url, null: false
      t.text :auth_token
      t.boolean :enabled, null: false, default: true

      t.timestamps
    end
  end
end
