# An OpenAI-compatible server: one listed under `endpoints:` in config/llm.yml,
# or a local Ollama / LM Studio, which are always checked.
#
# Its models are registered as provider "openai" with the endpoint's name in
# their metadata; Chat routes requests to the right server through a context.
class LlmEndpoint
  LOCAL = {
    "ollama" => ENV.fetch("OLLAMA_API_BASE", "http://localhost:11434/v1"),
    "lm-studio" => ENV.fetch("LM_STUDIO_API_BASE", "http://localhost:1234/v1")
  }.freeze

  attr_reader :name, :api_base, :api_key

  def self.all
    configured = Array(Rails.application.config_for(:llm)[:endpoints]).map { |attrs| new(**attrs.symbolize_keys) }
    local = LOCAL.map { |name, api_base| new(name:, api_base:, local: true) }
    configured + local.reject { |endpoint| configured.any? { |other| other.name == endpoint.name } }
  end

  def self.find(name)
    all.find { |endpoint| endpoint.name == name } if name
  end

  # Syncs every endpoint (or only local ones). Returns { endpoint => model count, or nil if unreachable }.
  def self.sync_all(local_only: false)
    results = all.select { |endpoint| !local_only || endpoint.local? }.to_h do |endpoint|
      [ endpoint, endpoint.sync! ]
    rescue Faraday::Error, JSON::ParserError, KeyError
      endpoint.unlist!
      [ endpoint, nil ]
    end

    # RubyLLM keeps the registry in memory per process; pick up the changes here.
    RubyLLM.models.load_from_store
    results
  end

  def initialize(name:, api_base:, api_key: nil, local: false)
    @name, @api_base, @api_key, @local = name.to_s, api_base, api_key, local
  end

  def local?
    @local
  end

  def model_count
    RubyLLM.models.chat_models.all.count { |model| model.metadata.to_h.with_indifferent_access[:endpoint] == name }
  end

  # Points the OpenAI provider at this server, inside a RubyLLM.context block.
  def configure(config)
    config.openai_api_base = api_base
    config.openai_api_key = api_key.presence || "none" # most local servers ignore it, the client needs one
    config.openai_protocol = :chat_completions         # local servers rarely implement /v1/responses
  end

  # Registers the models the server lists and hides ones it no longer does.
  # Returns how many it lists.
  def sync!
    listed = fetch_models.map { |model| register(model) }
    registered_models.reject { |record| listed.include?(record.model_id) }.each { |record| record.update!(unlisted_at: Time.current) }
    listed.size
  end

  def unlist!
    registered_models.each { |record| record.update!(unlisted_at: Time.current) }
  end

  private

  def fetch_models
    headers = api_key.present? ? { "Authorization" => "Bearer #{api_key}" } : {}
    response = Faraday.new(request: { open_timeout: 1, timeout: 5 }).get("#{api_base}/models", nil, headers)
    raise Faraday::Error, "HTTP #{response.status}" unless response.success?

    JSON.parse(response.body).fetch("data")
  end

  def register(model)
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

  # ponytail: filters in Ruby to stay database-agnostic; fine for a few thousand registry rows.
  def registered_models
    RubyLLM::ActiveRecord::Model.where(provider: "openai").select { |record| record.metadata.to_h["endpoint"] == name }
  end
end
