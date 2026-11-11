class AddNeedsSignInToConnectors < ActiveRecord::Migration[8.1]
  def change
    add_column :connectors, :needs_sign_in, :boolean, default: false, null: false
  end
end
