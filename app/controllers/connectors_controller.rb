class ConnectorsController < ApplicationController
  layout "settings"

  before_action :set_connector, only: %i[edit update destroy check]

  def index
    @connectors = Current.user.connectors.order(:name)
  end

  def new
    @connector = Current.user.connectors.new
  end

  def create
    @connector = Current.user.connectors.new(connector_params)
    if @connector.save
      redirect_to connectors_path, notice: "Added #{@connector.name}."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    # A blank token field keeps the saved token.
    attributes = connector_params
    attributes = attributes.except(:auth_token) if attributes[:auth_token].blank?

    if @connector.update(attributes)
      redirect_to connectors_path, notice: "Saved #{@connector.name}."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @connector.destroy!
    redirect_to connectors_path, notice: "Removed #{@connector.name}.", status: :see_other
  end

  # Connects to the server and lists its tools.
  def check
    tools = @connector.mcp.tools
    redirect_to connectors_path, notice: "#{@connector.name}: #{helpers.pluralize(tools.size, 'tool')} — #{tools.map(&:name).first(8).join(', ')}"
  rescue => error
    redirect_to connectors_path, alert: "#{@connector.name}: #{error.message}"
  end

  private

  def set_connector
    @connector = Current.user.connectors.find(params[:id])
  end

  def connector_params
    params.expect(connector: %i[name url auth_token enabled])
  end
end
