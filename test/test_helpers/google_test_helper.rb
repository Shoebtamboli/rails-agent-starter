# Stands in for Google in tests: GoogleAccount.http answers from Faraday's test adapter, and the
# OAuth client is configured through ENV.
module GoogleTestHelper
  extend ActiveSupport::Concern

  included do
    setup do
      @google_stubs = Faraday::Adapter::Test::Stubs.new
      @real_google_http = GoogleAccount.http
      GoogleAccount.http = Faraday.new { |builder| builder.request(:url_encoded); builder.adapter(:test, @google_stubs) }
      @google_env = ENV.to_h.slice("GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET")
      ENV.update("GOOGLE_CLIENT_ID" => "1234567890-test.apps.googleusercontent.com", "GOOGLE_CLIENT_SECRET" => "GOCSPX-test")
    end

    teardown do
      GoogleAccount.http = @real_google_http
      ENV.delete("GOOGLE_CLIENT_ID")
      ENV.delete("GOOGLE_CLIENT_SECRET")
      ENV.update(@google_env)
    end
  end

  def id_token_for(email)
    "header.#{Base64.urlsafe_encode64({ email: }.to_json, padding: false)}.signature"
  end

  # json(access_token: "x") or json({ error: ... }, status: 400)
  def json(body = {}, status: 200, **fields)
    [ status, { "Content-Type" => "application/json" }, body.merge(fields).to_json ]
  end

  def connected_google_account(user = users(:one), expires_at: 1.hour.from_now)
    user.create_google_account!(email: "one@gmail.com", access_token: "ya29.access", refresh_token: "1//refresh", expires_at:)
  end
end
