# Providers users can add a key for: every RubyLLM provider whose only setting is an API key.
# Azure, Bedrock and Vertex AI need cloud settings, so configure those in code; Ollama and GPUStack
# are servers, found as endpoints (config/llm.yml). Server-wide keys: credentials (anthropic_api_key)
# or ENV (ANTHROPIC_API_KEY).
labels = { "gemini" => "Google Gemini", "xai" => "xAI", "zai" => "Z.ai", "ollama_cloud" => "Ollama Cloud" }
Rails.application.config.x.llm_providers = RubyLLM::Provider.providers
  .select { |slug, provider| provider.configuration_requirements == [ :"#{slug}_api_key" ] }
  .to_h { |slug, provider| [ slug.to_s, labels.fetch(slug.to_s, provider.display_name) ] }
  .sort_by { |_slug, label| label.downcase }.to_h.freeze

RubyLLM.configure do |config|
  Rails.application.config.x.llm_providers.each_key do |provider|
    key = Rails.application.credentials.dig(:"#{provider}_api_key") || ENV["#{provider.upcase}_API_KEY"]
    config.public_send(:"#{provider}_api_key=", key) if key.present?
  end

  default_model = Rails.configuration.x.llm[:default_model]
  config.default_model = default_model if default_model.present?
end
