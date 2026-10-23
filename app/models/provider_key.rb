# A user's own API key for a hosted provider. It overrides any server-wide
# key for that user's chats (see Chat#prepare).
class ProviderKey < ApplicationRecord
  belongs_to :user
  encrypts :api_key

  validates :provider, inclusion: { in: ->(_) { Rails.configuration.x.llm_providers.keys } }, uniqueness: { scope: :user_id }
  validates :api_key, presence: true

  def label
    Rails.configuration.x.llm_providers[provider]
  end

  def masked_key
    "••••#{api_key.to_s.last(4)}"
  end
end
