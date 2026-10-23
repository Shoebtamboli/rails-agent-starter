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
  def apply_settings(model: nil, mode: nil, skill_names: nil, connector_ids: nil)
    self.mode = mode if MODES.key?(mode)
    self.skill_names = Array(skill_names).compact_blank & Skill.all.map(&:slug) unless skill_names.nil?
    self.connector_ids = user.connectors.where(id: Array(connector_ids).compact_blank).ids unless connector_ids.nil?
    save!

    provider, model_id = model.to_s.split(":", 2)
    with_model(model_id, provider:) if model_id.present? && [ provider, model_id ] != [ self.provider, self.model_id ]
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
    with_tools(nil).with_mcp(nil)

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
