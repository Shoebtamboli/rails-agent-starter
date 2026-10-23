# An MCP server reached over Streamable HTTP. Its tools become available in
# chats that enable it.
class Connector < ApplicationRecord
  belongs_to :user

  encrypts :auth_token

  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :url, presence: true
  validate :url_is_http

  scope :enabled, -> { where(enabled: true) }

  def mcp
    RubyLLM.mcp(url:, prefix: name.parameterize(separator: "_"), bearer_token: auth_token.presence, timeout: 30)
  end

  private

  def url_is_http
    uri = URI.parse(url.to_s)
    errors.add(:url, "must be an http:// or https:// URL") unless uri.is_a?(URI::HTTP) && uri.host.present?
  rescue URI::InvalidURIError
    errors.add(:url, "is not a valid URL")
  end
end
