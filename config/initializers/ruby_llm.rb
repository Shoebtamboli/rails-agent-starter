# Hosted providers people can add a key for. Server-wide keys come from
# credentials (bin/rails credentials:edit) or ENV, e.g. `anthropic_api_key: ...`
# or ANTHROPIC_API_KEY; users can also add their own in Settings → Models.
# Any provider RubyLLM supports can be added here.
Rails.application.config.x.llm_providers = {
  "openai" => "OpenAI",
  "anthropic" => "Anthropic",
  "gemini" => "Google Gemini",
  "deepseek" => "DeepSeek",
  "mistral" => "Mistral",
  "openrouter" => "OpenRouter",
  "xai" => "xAI"
}.freeze

RubyLLM.configure do |config|
  Rails.application.config.x.llm_providers.each_key do |provider|
    key = Rails.application.credentials.dig(:"#{provider}_api_key") || ENV["#{provider.upcase}_API_KEY"]
    config.public_send(:"#{provider}_api_key=", key) if key.present?
  end

  default_model = Rails.application.config_for(:llm)[:default_model]
  config.default_model = default_model if default_model.present?
end
