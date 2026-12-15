class ConnectorsController < ApplicationController
  layout "settings"

  before_action :set_connector, only: %i[edit update destroy]

  def index
    @connectors = Current.user.connectors.order(:name)
  end

  # The directory's token servers open this form filled in, with a link to where the token is made.
  def new
    @connector = Current.user.connectors.new(params.fetch(:connector, {}).permit(:name, :url))
    @token_url = Connector.directory_token_url(@connector.url)
  end

  def create
    @connector = Current.user.connectors.new(connector_params)
    if @connector.save
      if @connector.needs_sign_in? # straight to its Sign in button
        redirect_to connectors_path, notice: "Added #{@connector.name}. Sign in to use it."
      else
        redirect_to params[:return_to] == "directory" ? connectors_directory_path : connectors_path, notice: "Added #{@connector.name}."
      end
    else
      @token_url = Connector.directory_token_url(@connector.url)
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    attributes = connector_params
    attributes.delete(:auth_token) if attributes[:auth_token].blank?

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

  private

  def set_connector
    @connector = Current.user.connectors.find(params[:id])
  end

  def connector_params
    params.expect(connector: %i[name url auth_token enabled])
  end
end
