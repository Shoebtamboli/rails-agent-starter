# Ready-made MCP servers from config/connector_directory.yml that users add with one click.
class Connectors::DirectoriesController < ApplicationController
  layout "settings"

  def show
    @servers_by_category = Rails.application.config_for(:connector_directory)[:servers].group_by { |server| server[:category] }
    @added_urls = Current.user.connectors.pluck(:url).to_set
  end
end
