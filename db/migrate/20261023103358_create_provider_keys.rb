class CreateProviderKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :provider_keys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :provider, null: false
      t.text :api_key, null: false

      t.timestamps
    end
    add_index :provider_keys, %i[user_id provider], unique: true
  end
end
