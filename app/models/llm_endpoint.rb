# An OpenAI-compatible server listed under `endpoints:` in config/llm.yml.
#
# Its models are registered as provider "openai" with the endpoint's name in
# their metadata; Chat routes to the right server through a RubyLLM context.
class LlmEndpoint
  attr_reader :name, :api_base, :api_key

  def self.all
    Array(Rails.application.config_for(:llm)[:endpoints]).map { |attrs| new(**attrs.symbolize_keys) }
  end

  def self.find(name)
    all.find { |endpoint| endpoint.name == name } if name
  end

  def initialize(name:, api_base:, api_key: nil)
    @name, @api_base, @api_key = name.to_s, api_base, api_key
  end

  def context
    RubyLLM.context do |config|
      config.openai_api_base = api_base
      config.openai_api_key = api_key.presence || "none" # most local servers ignore it, the client needs one
      config.openai_protocol = :chat_completions         # local servers rarely implement /v1/responses
    end
  end

  # Registers every model the server lists. Returns the model ids.
  def sync!
    response = Faraday.get("#{api_base}/models", nil, api_key.present? ? { "Authorization" => "Bearer #{api_key}" } : {})
    raise "#{name}: HTTP #{response.status} from #{api_base}/models" unless response.success?

    JSON.parse(response.body).fetch("data", []).map do |model|
      record = RubyLLM::ActiveRecord::Model.find_or_initialize_by(model_id: model["id"], provider: "openai")
      record.update!(
        name: model["id"],
        context_window: model["max_model_len"] || model["context_length"],
        modalities: { input: %w[text], output: %w[text] },
        capabilities: %w[streaming function_calling],
        pricing: {},
        metadata: { endpoint: name },
        unlisted_at: nil
      )
      record.model_id
    end
  end
end
