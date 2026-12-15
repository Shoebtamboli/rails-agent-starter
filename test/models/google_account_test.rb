require "test_helper"
require_relative "../test_helpers/google_test_helper"

class GoogleAccountTest < ActiveSupport::TestCase
  include GoogleTestHelper

  test "connecting swaps the code for tokens and saves them encrypted with the account's email" do
    @google_stubs.post("https://oauth2.googleapis.com/token") do |env|
      assert_equal "authorization_code", Rack::Utils.parse_query(env.body)["grant_type"]
      json(access_token: "ya29.new", refresh_token: "1//new", expires_in: 3599, scope: GoogleAccount::SCOPES.join(" "), id_token: id_token_for("one@gmail.com"))
    end

    account = GoogleAccount.connect(users(:one), code: "4/code", redirect_uri: "http://localhost/callback")

    assert_equal "one@gmail.com", account.email
    assert_equal "ya29.new", account.reload.access_token
    assert_in_delta 1.hour.from_now, account.expires_at, 5.seconds
    raw = GoogleAccount.connection.select_value("SELECT refresh_token FROM google_accounts WHERE id = #{account.id}")
    assert_not_includes raw, "1//new"
  end

  test "a refused code is an error, and nothing is saved" do
    @google_stubs.post("https://oauth2.googleapis.com/token") { json({ error: "invalid_grant", error_description: "Bad Request" }, status: 400) }

    error = assert_raises(GoogleAccount::Error) { GoogleAccount.connect(users(:one), code: "old", redirect_uri: "x") }
    assert_match(/Bad Request/, error.message)
    assert_nil users(:one).reload.google_account
  end

  test "an expired access token is refreshed, and the refresh token is kept" do
    account = connected_google_account(expires_at: 1.minute.ago)
    @google_stubs.post("https://oauth2.googleapis.com/token") do |env|
      assert_equal "refresh_token", Rack::Utils.parse_query(env.body)["grant_type"]
      json(access_token: "ya29.refreshed", expires_in: 3599)
    end

    assert_equal "ya29.refreshed", account.fresh_access_token
    assert_equal "1//refresh", account.reload.refresh_token
  end

  test "disconnecting revokes access at Google, and forgets the account even when Google can't be reached" do
    account = connected_google_account
    @google_stubs.post("https://oauth2.googleapis.com/revoke") { raise Faraday::ConnectionFailed, "offline" }

    account.disconnect!
    assert_nil users(:one).reload.google_account
  end

  test "placeholder credentials leave Google switched off" do
    assert GoogleAccount.configured?

    ENV["GOOGLE_CLIENT_ID"] = "PASTE-CLIENT-ID.apps.googleusercontent.com"
    assert_not GoogleAccount.configured?
    assert GoogleAccount.placeholder?

    ENV["GOOGLE_CLIENT_ID"] = "1234567890-test.apps.googleusercontent.com"
    ENV["GOOGLE_CLIENT_SECRET"] = "PASTE-CLIENT-SECRET"
    assert_not GoogleAccount.configured?
  end

  test "the consent URL asks for read-only Drive access and a refresh token" do
    url = GoogleAccount.authorization_url(redirect_uri: "http://localhost/cb", state: "abc")
    query = Rack::Utils.parse_query(URI(url).query)

    assert_equal [ "1234567890-test.apps.googleusercontent.com", "abc", "offline", "consent" ], query.values_at("client_id", "state", "access_type", "prompt")
    assert_includes query["scope"], "https://www.googleapis.com/auth/drive.readonly"
  end
end
