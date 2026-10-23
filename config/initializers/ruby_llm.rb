RubyLLM.configure do |config|
  # Provider keys come from credentials (bin/rails credentials:edit) or ENV,
  # e.g. `anthropic_api_key: ...` or ANTHROPIC_API_KEY. Add any provider
  # RubyLLM supports to this list.
  %w[openai anthropic gemini deepseek mistral openrouter xai].each do |provider|
    key = Rails.application.credentials.dig(:"#{provider}_api_key") || ENV["#{provider.upcase}_API_KEY"]
    config.public_send(:"#{provider}_api_key=", key) if key.present?
  end

  default_model = Rails.application.config_for(:llm)[:default_model]
  config.default_model = default_model if default_model.present?
end
