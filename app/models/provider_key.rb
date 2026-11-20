class ProviderKey < ApplicationRecord
  encrypts :api_key
  normalizes :api_key, with: ->(key) { key.strip }

  belongs_to :user

  validates :provider, inclusion: { in: ->(_) { Rails.configuration.x.llm_providers.keys } }, uniqueness: { scope: :user_id }
  validates :api_key, presence: true

  def self.label_for(provider)
    Rails.configuration.x.llm_providers.fetch(provider, provider)
  end

  def label
    self.class.label_for(provider)
  end

  def masked_key
    "••••#{api_key.to_s.last(4)}"
  end
end
