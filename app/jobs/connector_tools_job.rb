class ConnectorToolsJob < ApplicationJob
  def perform(connector)
    connector.refresh_tools
  rescue => error
    Rails.error.report(error, severity: :warning) # the server may just be down; Test shows the error
  end
end
