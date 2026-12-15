class AddPublicIdToChats < ActiveRecord::Migration[8.1]
  def up
    add_column :chats, :public_id, :string
    select_values("SELECT id FROM chats").each do |id|
      execute "UPDATE chats SET public_id = #{quote(SecureRandom.base58(24))} WHERE id = #{id.to_i}"
    end
    change_column_null :chats, :public_id, false
    add_index :chats, :public_id, unique: true
  end

  def down
    remove_column :chats, :public_id
  end
end
