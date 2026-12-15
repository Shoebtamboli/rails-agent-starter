# Connects and disconnects the user's Google account (GoogleAccount), for the Google Drive tools.
class GoogleAccountsController < ApplicationController
  # Starting a connection, and finishing one, each call Google.
  rate_limit to: 10, within: 1.minute, by: -> { Current.user.id }, only: %i[create show],
    with: -> { redirect_to connectors_path, alert: "Try again in a minute." }

  before_action :require_google_setup, only: %i[create show]

  # Sends the user to Google's consent screen.
  def create
    session[:google_oauth_state] = state = SecureRandom.urlsafe_base64(24)
    redirect_to GoogleAccount.authorization_url(redirect_uri: google_account_callback_url, state:), allow_other_host: true
  end

  # Google sends the user back here with a code, or with an error if they declined.
  def show
    expected = session.delete(:google_oauth_state).to_s
    unless expected.present? && ActiveSupport::SecurityUtils.secure_compare(expected, params[:state].to_s)
      return redirect_to connectors_path, alert: "That Google sign-in didn't start here. Try Connect again."
    end
    return redirect_to connectors_path, alert: "Google account not connected (#{params[:error]})." if params[:error].present?

    account = GoogleAccount.connect(Current.user, code: params.require(:code), redirect_uri: google_account_callback_url)
    redirect_to connectors_path, notice: "Connected #{account.email}. Switch on Google Drive per chat from the composer's Connectors menu."
  rescue GoogleAccount::Error, Faraday::Error, KeyError => error
    redirect_to connectors_path, alert: "Couldn't connect your Google account: #{error.message}"
  end

  def destroy
    Current.user.google_account&.disconnect!
    redirect_to connectors_path, notice: "Google account disconnected.", status: :see_other
  end

  private

  def require_google_setup
    redirect_to connectors_path, alert: "Google isn't set up on this server yet. See the README's Google Drive section." unless GoogleAccount.configured?
  end
end
