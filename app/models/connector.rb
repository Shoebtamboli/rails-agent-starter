require "resolv"

# An MCP server reached over Streamable HTTP.
class Connector < ApplicationRecord
  # Hosts that resolve to these, besides private, loopback and link-local ones, aren't public servers.
  NON_PUBLIC = %w[0.0.0.0/8 100.64.0.0/10 224.0.0.0/3 ::/128 ff00::/8].map { |range| IPAddr.new(range) }.freeze

  encrypts :auth_token

  belongs_to :user

  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :url, presence: true
  validate :url_is_allowed, if: :url_changed? # Connector#mcp checks again before each connection

  scope :enabled, -> { where(enabled: true) }

  # A server the directory marks sign_in shows Sign in right away, before the first check answers 401.
  before_create -> { self.needs_sign_in = true }, if: -> { auth_token.blank? && self.class.directory_sign_in?(url) }

  after_save_commit :refresh_tools_later, if: -> { saved_change_to_url? || saved_change_to_auth_token? }
  after_update -> { forget_sign_in(url_before_last_save) }, if: :saved_change_to_url?
  after_destroy -> { forget_sign_in(url) }

  # ponytail: checked on save and before each connection, so a DNS answer that changes in between
  # can still reach a private address. Route outbound traffic through an egress proxy if that matters.
  def self.public_host?(host)
    addresses = Resolv.getaddresses(host).map { |address| IPAddr.new(address).native }
    addresses.any? && addresses.none? do |ip|
      ip.private? || ip.loopback? || ip.link_local? || NON_PUBLIC.any? { |range| range.include?(ip) }
    end
  rescue IPAddr::InvalidAddressError
    false
  end

  def self.directory_sign_in?(url)
    Rails.configuration.x.connector_directory[:servers].any? { |server| server[:sign_in] && server[:url] == url }
  end

  def self.directory_token_url(url)
    Rails.configuration.x.connector_directory[:servers].find { |server| server[:url] == url }&.dig(:token_url) if url.present?
  end

  def mcp
    problems = errors_for_url
    raise ArgumentError, "#{name}'s URL is not allowed: #{problems.to_sentence}" if problems.any?

    RubyLLM.mcp(url:, prefix: tool_prefix, bearer_token: auth_token.presence, oauth: oauth_settings, timeout: 30)
  end

  def refresh_tools_later
    ConnectorToolsJob.perform_later(self)
  end

  # A 401 from a server we reach without a bearer token means the user has to sign in (again).
  def refresh_tools
    update!(tool_names: mcp.tools.map { |tool| tool.name.delete_prefix("#{tool_prefix}_") }, needs_sign_in: false)
  rescue RubyLLM::UnauthorizedError
    update!(needs_sign_in: true) if oauth_settings
    raise
  end

  private

  # Without a bearer token, servers that answer 401 use OAuth: ruby_llm discovers the
  # authorization server, registers this app as a client, and stores the user's tokens
  # encrypted in ruby_llm_mcp_credentials. Public servers never answer 401, so it stays unused.
  def oauth_settings
    { owner: user } if auth_token.blank?
  end

  # Tokens are stored per user and server URL, so keep them while another connector uses the URL.
  def forget_sign_in(server_url)
    RubyLLM.mcp(url: server_url, oauth: { owner: user }).deauthorize unless user.connectors.exists?(url: server_url)
  end

  def tool_prefix
    name.parameterize(separator: "_")
  end

  def url_is_allowed
    errors_for_url.each { |message| errors.add(:url, message) }
  end

  # Private addresses are allowed outside production, for MCP servers on your own machine or network.
  def errors_for_url
    uri = URI.parse(url.to_s)

    if !uri.is_a?(URI::HTTP) || uri.host.blank?
      [ "must be an http:// or https:// URL" ]
    elsif Rails.configuration.x.allow_private_connectors
      []
    elsif uri.scheme != "https"
      [ "must use https://" ]
    elsif !self.class.public_host?(uri.hostname)
      [ "must point to a public server, not a private or local address" ]
    else
      []
    end
  rescue URI::InvalidURIError
    [ "is not a valid URL" ]
  end
end
