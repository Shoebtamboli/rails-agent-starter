# OAuth sign-in for connectors whose server answers 401. ruby_llm does the protocol work:
# discovery, dynamic client registration, PKCE, and storing the tokens.
class Connectors::SignInsController < ApplicationController
  rescue_from RubyLLM::Error, RubyLLM::ConfigurationError, Faraday::Error, ArgumentError do |error|
    redirect_to connectors_path, alert: "Couldn't sign in to #{@connector&.name || "the server"}: #{error.message}"
  end

  # Sends the user to the server's sign-in page.
  def create
    @connector = Current.user.connectors.find(params[:connector_id])
    session[:signing_in_connector_id] = @connector.id
    redirect_to @connector.mcp.authorization_url(redirect_uri: connector_sign_in_callback_url), allow_other_host: true
  end

  # The server sends the user back here. ruby_llm checks the state and PKCE verifier, then saves the tokens.
  def show
    @connector = Current.user.connectors.find(session.delete(:signing_in_connector_id))
    @connector.mcp.authorize(params)
    @connector.refresh_tools
    redirect_to connectors_path, notice: "Signed in to #{@connector.name}: #{helpers.pluralize(@connector.tool_names.size, 'tool')}."
  end
end
