# An MCP server reached over Streamable HTTP.
class Connector < ApplicationRecord
  belongs_to :user

  encrypts :auth_token

  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :url, presence: true
  validate :url_is_allowed

  scope :enabled, -> { where(enabled: true) }

  after_save_commit :refresh_tools_later, if: -> { saved_change_to_url? || saved_change_to_auth_token? }

  # Hosts that resolve to these, besides private, loopback and link-local ones, aren't public servers.
  NON_PUBLIC = %w[0.0.0.0/8 100.64.0.0/10 224.0.0.0/3 ::/128 ff00::/8].map { |range| IPAddr.new(range) }.freeze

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

  def mcp
    problems = errors_for_url
    raise ArgumentError, "#{name}'s URL is not allowed: #{problems.to_sentence}" if problems.any?

    RubyLLM.mcp(url:, prefix: tool_prefix, bearer_token: auth_token.presence, timeout: 30)
  end

  def refresh_tools_later
    ConnectorToolsJob.perform_later(self)
  end

  def refresh_tools
    update_column(:tool_names, mcp.tools.map { |tool| tool.name.delete_prefix("#{tool_prefix}_") })
  end

  private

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
