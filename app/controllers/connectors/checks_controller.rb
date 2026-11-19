class Connectors::ChecksController < ApplicationController
  before_action :set_connector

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
