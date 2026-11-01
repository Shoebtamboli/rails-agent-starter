module Chat::Configurable
  extend ActiveSupport::Concern

  MODES = {
    "auto" => "Tools run without asking.",
    "manual" => "Every tool call waits for your approval.",
    "plan" => "Read-only: proposes a plan for you to approve first."
  }.freeze

  PLAN_INSTRUCTIONS = <<~TEXT.squish
    You are in plan mode. Do not carry out the task yet. If useful, investigate
    with the read-only tools you have, then reply with a short numbered plan of
    the steps you would take and ask the user to approve it.
  TEXT

  included do
    validates :mode, inclusion: { in: MODES.keys }
  end

  def skills
    Skill.where(skill_names)
  end

  def connectors
    user.connectors.enabled.where(id: connector_ids)
  end

  def endpoint
    LlmEndpoint.find(model&.metadata&.dig("endpoint"))
  end

  def apply_settings(model: nil, mode: nil, skill_names: nil, connector_ids: nil, web_search: nil)
    self.mode = mode if MODES.key?(mode)
    self.web_search = ActiveModel::Type::Boolean.new.cast(web_search) unless web_search.nil?
    self.skill_names = Array(skill_names).compact_blank & Skill.all.map(&:slug) unless skill_names.nil?
    self.connector_ids = user.connectors.where(id: Array(connector_ids).compact_blank).ids unless connector_ids.nil?

    # Not with_model: it builds a client from the global config, which fails for endpoint models.
    provider, model_id = model.to_s.split(":", 2)
    if model_id.present? && [ provider, model_id ] != [ self.provider, self.model_id ]
      self.model = model_id
      self.provider = provider
    end

    save!
    self
  end

  def supports_tools?
    registry_model.supports?(:function_calling)
  rescue RubyLLM::ModelNotFoundError
    true
  end

  def supports_web_search?
    WebSearch.supported?(registry_model)
  rescue RubyLLM::ModelNotFoundError
    false
  end

  # Names of the chat's skills and connectors whose tools the model can't use.
  def tools_switched_off
    supports_tools? ? [] : skills.select { |skill| skill.tools.any? }.map(&:name) + connectors.pluck(:name)
  end

  def model_key
    "#{provider}:#{model_id}" if persisted?
  end

  # A throwaway RubyLLM chat with this chat's model, keys and endpoint; nothing it does is saved here.
  def side_chat
    load_model_into_registry
    llm_context.chat(model: model_id, provider: provider&.to_sym)
  end

  # RubyLLM keeps tools, MCP servers, instructions and routing in memory only,
  # so they are rebuilt from the saved settings before each run.
  def prepare
    load_model_into_registry
    with_context(llm_context)
    with_instructions(instructions, persist: false) if instructions.present?
    with_tools(nil).with_mcp(nil).with_provider_tools(nil)
    with_provider_tools(:web_search) if web_search? && supports_web_search?

    if supports_tools?
      case mode
      when "plan"
        with_tools(*skill_tools.select(&:read_only?), *mcp_servers.flat_map { |server| server.tools.select(&:read_only?) })
      when "manual"
        with_tools(*skill_tools.map { |tool| requiring_approval(tool) })
        with_mcp(*mcp_servers.each { |server| server.class.requires_approval }) if connectors.any?
      else
        with_tools(*skill_tools)
        with_mcp(*mcp_servers) if connectors.any?
      end
    end

    self
  end

  private

  def registry_model
    RubyLLM.models.find(model_id, provider: provider&.to_sym)
  end

  def llm_context
    keys = user.provider_keys.to_a
    RubyLLM.context do |config|
      keys.each { |key| config.public_send(:"#{key.provider}_api_key=", key.api_key) }
      endpoint&.configure(config)
    end
  end

  # The registry is cached per process, so models another process registered need a reload.
  def load_model_into_registry
    registry_model
  rescue RubyLLM::ModelNotFoundError
    RubyLLM.models.load_from_store
  end

  def instructions
    [ *skills.map(&:instructions), (PLAN_INSTRUCTIONS if mode == "plan"), summary_instructions ].compact.join("\n\n")
  end

  def skill_tools
    skills.flat_map(&:tools).uniq
  end

  def mcp_servers
    connectors.map(&:mcp)
  end

  def requiring_approval(tool_class)
    Class.new(tool_class) do
      requires_approval
      define_singleton_method(:tool_name) { tool_class.tool_name }
    end
  end
end
