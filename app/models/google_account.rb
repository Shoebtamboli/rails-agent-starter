# A user's connected Google account, for the Google Drive tools (app/tools/google_drive_*.rb).
#
# Whoever runs the app creates one OAuth client in Google Cloud (see docs/connectors.md) and puts its id and
# secret in credentials (google: client_id, client_secret) or GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET, which win.
# Each user then connects their own account; their tokens are stored encrypted.
class GoogleAccount < ApplicationRecord
  # drive.readonly is a restricted scope: fine for up to 100 test users while the Google app is in
  # testing, but opening it to anyone needs Google's verification. See docs/connectors.md.
  SCOPES = %w[openid email https://www.googleapis.com/auth/drive.readonly].freeze
  AUTHORIZE_URL = "https://accounts.google.com/o/oauth2/v2/auth".freeze
  TOKEN_URL = "https://oauth2.googleapis.com/token".freeze
  REVOKE_URL = "https://oauth2.googleapis.com/revoke".freeze

  class Error < StandardError; end

  # Every request to Google goes through this, so tests can swap in Faraday's test adapter.
  cattr_accessor :http, default: Faraday.new(request: { open_timeout: 5, timeout: 20 })

  encrypts :access_token, :refresh_token

  belongs_to :user

  # ENV wins over credentials, so a deploy (or a test) can override what's in the credentials file.
  def self.client_id
    ENV.fetch("GOOGLE_CLIENT_ID") { Rails.application.credentials.dig(:google, :client_id) }
  end

  def self.client_secret
    ENV.fetch("GOOGLE_CLIENT_SECRET") { Rails.application.credentials.dig(:google, :client_secret) }
  end

  # A real client id looks like 1234567890-abc123.apps.googleusercontent.com; placeholders such as
  # "PASTE-CLIENT-ID" leave Google switched off instead of failing at Google's sign-in page.
  def self.configured?
    client_id.to_s.match?(/\A\d+-\w+\.apps\.googleusercontent\.com\z/) && client_secret.present? && !client_secret.match?(/paste|your|change|example/i)
  end

  # Credentials were added, but they're placeholders: the Connectors page says so.
  def self.placeholder?
    !configured? && (client_id.present? || client_secret.present?)
  end

  # access_type=offline and prompt=consent so Google returns a refresh token every time.
  def self.authorization_url(redirect_uri:, state:)
    query = { client_id:, redirect_uri:, state:, response_type: "code", scope: SCOPES.join(" "),
              access_type: "offline", prompt: "consent", include_granted_scopes: "true" }
    "#{AUTHORIZE_URL}?#{query.to_query}"
  end

  # Swaps the code from Google's redirect for tokens, and saves them for +user+.
  def self.connect(user, code:, redirect_uri:)
    tokens = request_tokens(grant_type: "authorization_code", code:, redirect_uri:)
    account = user.google_account || user.build_google_account
    account.update!(email: email_from(tokens.fetch("id_token")), **token_attributes(tokens))
    account
  end

  # The id token comes straight from Google's token endpoint over TLS, so its claims are read
  # without checking the signature (OpenID Connect Core, section 3.1.3.7).
  def self.email_from(id_token)
    payload = id_token.split(".").second.to_s
    JSON.parse(Base64.urlsafe_decode64(payload + "=" * (-payload.size % 4))).fetch("email")
  end

  def self.request_tokens(**params)
    response = http.post(TOKEN_URL, { client_id:, client_secret: }.merge(params))
    body = JSON.parse(response.body) rescue {}
    raise Error, "Google refused the request: #{body["error_description"] || body["error"] || "HTTP #{response.status}"}" unless response.success?

    body
  end

  def self.token_attributes(tokens)
    { access_token: tokens.fetch("access_token"), expires_at: tokens.fetch("expires_in").to_i.seconds.from_now,
      scope: tokens["scope"], refresh_token: tokens["refresh_token"] }.compact
  end

  # An access token good for at least another minute, refreshed when it isn't.
  def fresh_access_token
    if expires_at < 1.minute.from_now
      raise Error, "Google access has expired. Connect your Google account again." if refresh_token.blank?

      update!(self.class.token_attributes(self.class.request_tokens(grant_type: "refresh_token", refresh_token:)))
    end
    access_token
  end

  # Revokes access at Google too; it's gone here even if Google can't be reached.
  def disconnect!
    self.class.http.post(REVOKE_URL, { token: refresh_token || access_token })
  rescue Faraday::Error
    nil
  ensure
    destroy!
  end

  def drive
    GoogleDrive.new(self)
  end
end
