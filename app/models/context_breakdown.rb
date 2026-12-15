# How a chat's context window is used, for the composer's context popover. Works with any model,
# local ones included: each part is estimated from the text it sends, then the parts are scaled to
# the token count the provider reported for the chat's last request, when there is one.
class ContextBreakdown
  # ponytail: one ratio for every tokenizer, so parts are approximate; the total is the provider's
  # own count once the chat has a reply. RubyLLM.tokenize is exact where a provider has a tokenizer.
  CHARS_PER_TOKEN = 4.0

  Part = Data.define(:label, :tokens, :color)

  attr_reader :chat

  # +chat+ must be prepared (Chat#prepare), so its tools, MCP servers and instructions are loaded.
  def initialize(chat)
    @chat = chat
  end

  def window
    chat.context_window
  end

  # Whether the total comes from the provider, rather than only from estimates.
  def measured?
    chat.context_tokens.present?
  end

  def used
    chat.context_tokens || parts.sum(&:tokens)
  end

  # Kept free so the chat summarizes before the window fills (summarize_at in config/llm.yml).
  def summarize_buffer
    (window * (1 - chat.summarize_at)).round if window && chat.summarize_at
  end

  def free
    [ window - used - summarize_buffer.to_i, 0 ].max if window
  end

  def percent(tokens)
    window.to_i.positive? ? (tokens.to_f / window * 100).round(1) : nil
  end

  def parts
    @parts ||= begin
      estimates = estimated_chars.transform_values { |chars| chars / CHARS_PER_TOKEN }
      total = estimates.values.sum
      scale = measured? && total.positive? ? chat.context_tokens / total : 1

      estimates.filter_map do |(label, color), tokens|
        Part.new(label:, tokens: (tokens * scale).round, color:) if tokens.positive? || label == "Messages"
      end
    end
  end

  # Set when the chat's MCP servers couldn't be reached, so their tools aren't counted.
  def tools_error
    tool_chars
    @tools_error
  end

  private

  def estimated_chars
    summary = chat.context_summary.to_s.size
    {
      [ "Messages", "bg-blue-500" ] => message_chars,
      [ "MCP tools", "bg-orange-500" ] => tool_chars[:mcp],
      [ "Tools", "bg-emerald-500" ] => tool_chars[:other],
      [ "System prompt", "bg-neutral-500" ] => [ chat.instructions.size - summary, 0 ].max,
      [ "Summary", "bg-violet-500" ] => summary
    }
  end

  # What RubyLLM sends: messages after the summary, with their tool calls.
  def message_chars
    scope = chat.messages.includes(:ruby_llm_tool_calls)
    scope = scope.where(id: chat.summarized_through_id.next..) if chat.summarized?
    scope.sum { |message| message.content.to_s.size + message.ruby_llm_tool_calls.sum { |call| call.name.size + call.arguments.to_json.size } }
  end

  # Tool definitions: name, description and parameter schema. Listing MCP tools connects to their servers.
  def tool_chars
    @tool_chars ||= chat.to_llm.tools.values.each_with_object({ mcp: 0, other: 0 }) do |tool, sizes|
      sizes[tool.is_a?(RubyLLM::MCP::Tool) ? :mcp : :other] += tool.name.size + tool.description.to_s.size + tool.parameters_schema.to_json.size
    end
  rescue RubyLLM::Error, Faraday::Error, ArgumentError => error
    @tools_error = error.message
    @tool_chars = { mcp: 0, other: 0 }
  end
end
