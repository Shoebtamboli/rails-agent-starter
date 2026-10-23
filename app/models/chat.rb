class Chat < ApplicationRecord
  acts_as_chat
  belongs_to :user

  # RubyLLM deletes a chat's usage rows with the chat. Unlink them first so
  # the user's usage history stays complete; they remain attributed to the
  # user as owner (see ChatResponseJob).
  before_destroy prepend: true do
    ruby_llm_usages.update_all(chat_id: nil, chat_type: nil, message_id: nil, message_type: nil)
  end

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

  validates :mode, inclusion: { in: MODES.keys }

  def skills
    Skill.where(skill_names)
  end

  def connectors
    user.connectors.enabled.where(id: connector_ids)
  end

  def endpoint
    LlmEndpoint.find(model&.metadata&.dig("endpoint"))
  end

  # Applies the composer's settings. Unknown skills and connectors are dropped.
  def apply_settings(model: nil, mode: nil, skill_names: nil, connector_ids: nil, web_search: nil)
    self.mode = mode if MODES.key?(mode)
    self.web_search = ActiveModel::Type::Boolean.new.cast(web_search) unless web_search.nil?
    self.skill_names = Array(skill_names).compact_blank & Skill.all.map(&:slug) unless skill_names.nil?
    self.connector_ids = user.connectors.where(id: Array(connector_ids).compact_blank).ids unless connector_ids.nil?

    # Assign rather than with_model: with_model builds the provider client from
    # the global config, which fails for endpoint models and per-user keys.
    # The model is resolved on save; #prepare builds the client with the right context.
    provider, model_id = model.to_s.split(":", 2)
    if model_id.present? && [ provider, model_id ] != [ self.provider, self.model_id ]
      self.model = model_id
      self.provider = provider
    end

    save!
    self
  end

  # True when the last assistant message has tool calls without results,
  # i.e. the chat stopped to wait for approvals. A database check, so pages
  # only call #prepare (which may contact MCP servers) when it matters.
  def paused_on_tools?
    last = messages.order(:id).last
    last&.role.to_s == "assistant" && last.ruby_llm_tool_calls.any? { |tool_call| tool_call.result_id.nil? }
  end

  # True when plan mode produced an answer the user can approve.
  def plan_ready?
    mode == "plan" && !paused_on_tools? && messages.order(:id).last&.then { |m| m.role.to_s == "assistant" && m.content.present? }
  end

  # True while a reply is being written: the newest message is an assistant
  # placeholder that hasn't received any text yet. Lets a reloaded page
  # still offer Stop.
  def responding?
    last = messages.order(:id).last
    last&.role.to_s == "assistant" && last.content.blank? && !paused_on_tools? && last.created_at > 10.minutes.ago
  end

  # Drops everything after the last user message and asks for a new reply.
  def regenerate!
    last_user_message = messages.where(role: "user").order(:id).last
    return false unless last_user_message

    messages.where("id > ?", last_user_message.id).destroy_all
    ChatResponseJob.perform_later(id)
  end

  # A throwaway RubyLLM chat on this chat's model, keys and endpoint, for side
  # tasks like naming the chat. Nothing it does is saved to this chat.
  def side_chat
    load_model_into_registry
    llm_context.chat(model: model_id, provider: provider&.to_sym)
  end

  def self.clean_title(text)
    text.to_s.lines.first.to_s.sub(/\A\W*title\s*:\s*/i, "").delete("\"*#`").squish.truncate(60).presence
  end

  # Whether the chat's model can call tools, per the model registry. Models
  # missing from the registry get the benefit of the doubt.
  def supports_tools?
    RubyLLM.models.find(model_id, provider: provider&.to_sym).supports?(:function_calling)
  rescue RubyLLM::ModelNotFoundError
    true
  end

  def supports_web_search?
    WebSearch.supported?(RubyLLM.models.find(model_id, provider: provider&.to_sym))
  rescue RubyLLM::ModelNotFoundError
    false
  end

  # True when skills with tools or connectors are switched on but the model
  # can't use them, so #prepare leaves them out.
  def tools_unsupported?
    (skill_tools.any? || connectors.any?) && !supports_tools?
  end

  # Uploads the files and answers in the background.
  def send_message(content, files: [])
    blobs = files.map do |file|
      ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename, content_type: file.content_type)
    end
    ChatResponseJob.perform_later(id, content, blobs.map(&:signed_id))
  end

  # Tools, MCP servers, instructions and endpoint routing are runtime-only in
  # RubyLLM, so they are rebuilt from the chat's settings before every run
  # and before reading pending approvals.
  def prepare
    load_model_into_registry
    with_context(llm_context)
    with_instructions(instructions, persist: false) if instructions.present?
    with_tools(nil).with_mcp(nil).with_provider_tools(nil)
    # Hosted search runs at the provider: no approval step, and read-only, so
    # it stays on in every mode.
    with_provider_tools(:web_search) if web_search? && supports_web_search?
    return self unless supports_tools? # sending tools to such a model fails the whole request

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
    self
  end

  private

  # The user's own API keys override server-wide ones, and endpoint models
  # point the OpenAI provider at their server.
  def llm_context
    keys = user.provider_keys.to_a
    RubyLLM.context do |config|
      keys.each { |key| config.public_send(:"#{key.provider}_api_key=", key.api_key) }
      endpoint&.configure(config)
    end
  end

  # RubyLLM caches the model registry per process, so a model registered by
  # another process (say, a local server detected by the web app) is missing
  # here until the registry is reloaded.
  def load_model_into_registry
    RubyLLM.models.find(model_id, provider: provider&.to_sym)
  rescue RubyLLM::ModelNotFoundError
    RubyLLM.models.load_from_store
  end

  def instructions
    [ *skills.map(&:instructions), (PLAN_INSTRUCTIONS if mode == "plan") ].compact.join("\n\n")
  end

  def skill_tools
    skills.flat_map(&:tools).uniq
  end

  def mcp_servers
    connectors.map(&:mcp)
  end

  # Same tool, same name, but it pauses for approval. Only this chat sees it.
  def requiring_approval(tool_class)
    Class.new(tool_class) do
      requires_approval
      define_singleton_method(:tool_name) { tool_class.tool_name }
    end
  end
end
