class Connectors::ChecksController < ApplicationController
  before_action :set_connector

  def create
    tools = @connector.mcp.tools
    redirect_to connectors_path, notice: "#{@connector.name}: #{helpers.pluralize(tools.size, 'tool')} — #{tools.map(&:name).first(8).join(', ')}"
  rescue => error
    redirect_to connectors_path, alert: "#{@connector.name}: #{error.message}"
  end

  private

  def set_connector
    @connector = Current.user.connectors.find(params[:connector_id])
  end
end
