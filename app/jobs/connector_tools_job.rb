class ConnectorToolsJob < ApplicationJob
  def perform(connector)
    connector.refresh_tools
  rescue => error
    Rails.logger.warn("Could not list tools for connector #{connector.id}: #{error.message}") # Test shows the error
  end
end
