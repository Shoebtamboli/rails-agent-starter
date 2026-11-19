class ConnectorToolsJob < ApplicationJob
  def perform(connector)
    connector.refresh_tools
  rescue RubyLLM::UnauthorizedError
    # needs_sign_in is now set, and the Connectors page shows a Sign in button
  rescue RubyLLM::Error, ArgumentError => error
    Rails.error.report(error, severity: :warning) # the server may just be down; Test shows the error
  end
end
