require "test_helper"
require_relative "../test_helpers/google_test_helper"

class GoogleAccountsTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper

  setup { sign_in_as users(:one) }

  test "connecting goes to Google's consent screen, and the callback saves the account" do
    get connectors_path
    assert_select "button", text: "Connect Google account"

    post google_account_path
    assert_response :redirect
    location = URI(response.location)
    assert_equal "accounts.google.com", location.host
    state = Rack::Utils.parse_query(location.query)["state"]

    @google_stubs.post("https://oauth2.googleapis.com/token") { json(access_token: "ya29.a", refresh_token: "1//r", expires_in: 3599, id_token: id_token_for("one@gmail.com")) }
    get google_account_callback_path, params: { code: "4/code", state: }
    assert_redirected_to connectors_path
    assert_equal "one@gmail.com", users(:one).reload.google_account.email

    follow_redirect!
    assert_select "p", text: /Connected as one@gmail.com/
  end

  test "a callback that didn't start here, or that the user declined, connects nothing" do
    post google_account_path
    get google_account_callback_path, params: { code: "4/code", state: "forged" }
    assert_redirected_to connectors_path
    assert_match(/didn't start here/, flash[:alert])

    post google_account_path
    state = Rack::Utils.parse_query(URI(response.location).query)["state"]
    get google_account_callback_path, params: { error: "access_denied", state: }
    assert_match(/access_denied/, flash[:alert])
    assert_nil users(:one).reload.google_account
  end

  test "disconnecting forgets the account" do
    connected_google_account
    @google_stubs.post("https://oauth2.googleapis.com/revoke") { [ 200, {}, "" ] }

    delete google_account_path
    assert_redirected_to connectors_path
    assert_nil users(:one).reload.google_account
  end

  test "without a Google OAuth client, the page says so and connecting is refused" do
    ENV.update("GOOGLE_CLIENT_ID" => "", "GOOGLE_CLIENT_SECRET" => "") # blank, so the credentials file isn't read either

    get connectors_path
    assert_select "button", text: "Connect Google account", count: 0
    assert_select "p", text: /Not set up on this server yet/
    assert_select "details code", text: "http://www.example.com/settings/google_account/callback"

    post google_account_path
    assert_match(/isn't set up/, flash[:alert])
  end
end
