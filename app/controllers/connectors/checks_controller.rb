class Connectors::ChecksController < ApplicationController
  before_action :set_connector
  # Each check connects to the server.
  rate_limit to: 10, within: 1.minute, by: -> { Current.user.id },
    with: -> { redirect_to connectors_path, alert: "Try again in a minute." }

  def create
    @connector.refresh_tools
    redirect_to connectors_path, notice: "#{@connector.name} is working: #{helpers.pluralize(@connector.tool_names.size, 'tool')}."
  rescue RubyLLM::Error, ArgumentError => error # can't connect, or the URL isn't allowed
    redirect_to connectors_path, alert: "#{@connector.name}: #{error.message}"
  end

  private

  def set_connector
    @connector = Current.user.connectors.find(params[:connector_id])
  end
end
