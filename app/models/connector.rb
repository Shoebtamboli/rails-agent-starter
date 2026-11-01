# An MCP server reached over Streamable HTTP.
class Connector < ApplicationRecord
  belongs_to :user

  encrypts :auth_token

  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :url, presence: true
  validate :url_is_http

  scope :enabled, -> { where(enabled: true) }

  after_save_commit :refresh_tools_later, if: -> { saved_change_to_url? || saved_change_to_auth_token? }

  def mcp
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

  def url_is_http
    uri = URI.parse(url.to_s)
    errors.add(:url, "must be an http:// or https:// URL") unless uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:url, "is not a valid URL")
  end
end
