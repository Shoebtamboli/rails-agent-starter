class CreateScheduledTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :scheduled_tasks do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.text :prompt, null: false
      t.string :frequency, null: false, default: "daily"
      t.string :run_time, null: false, default: "09:00" # HH:MM in time_zone
      t.integer :weekday, null: false, default: 1       # 0 is Sunday; for weekly tasks
      t.string :time_zone, null: false, default: "UTC"
      t.string :model, null: false                      # provider:model_id, as the composer sends it
      t.string :mode, null: false, default: "auto"
      t.json :skill_names, null: false, default: []
      t.json :connector_ids, null: false, default: []   # the Connectors menu's values
      t.boolean :enabled, null: false, default: true
      t.datetime :next_run_at
      t.datetime :last_run_at
      t.references :last_chat, foreign_key: { to_table: :chats, on_delete: :nullify }
      t.string :last_error
      t.timestamps
    end

    add_index :scheduled_tasks, :next_run_at, where: "enabled"
  end
end
