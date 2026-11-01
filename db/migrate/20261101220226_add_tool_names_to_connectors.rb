class AddToolNamesToConnectors < ActiveRecord::Migration[8.1]
  def change
    add_column :connectors, :tool_names, :json
  end
end
