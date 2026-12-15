# A development account, so you can sign in right after bin/setup. It's an admin, and gets the starter connectors
# (config/starter.yml) and the vendor-run Docs & Search servers from config/connector_directory.yml.
# Safe to re-run: existing connectors are kept, missing ones are added.
if Rails.env.development?
  user = User.find_or_create_by!(email_address: "dev@example.com") { |new_user| new_user.password = "dev-password-123" }
  user.update!(admin: true)
  user.add_starter_connectors

  Rails.configuration.x.connector_directory[:servers].select { |server| server[:category] == "Docs & Search" }.each do |server|
    user.connectors.create(name: server[:name], url: server[:url]) # skipped when one with that name exists
  end

  # The jobs saving enqueued run in this process, which exits before they finish: list tools now.
  user.connectors.where(tool_names: nil).find_each { |connector| ConnectorToolsJob.perform_now(connector) }
end
