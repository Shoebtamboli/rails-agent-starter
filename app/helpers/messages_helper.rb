module MessagesHelper
  MARKDOWN = Redcarpet::Markdown.new(
    Redcarpet::Render::HTML.new(filter_html: true, hard_wrap: true, link_attributes: { target: "_blank", rel: "noopener" }),
    fenced_code_blocks: true, tables: true, autolink: true, strikethrough: true, no_intra_emphasis: true
  )

  def markdown(text)
    return "" if text.blank?

    MARKDOWN.render(text).html_safe
  end

  def tool_call_arguments(tool_call)
    tool_call.arguments.map { |key, value| "#{key}: #{value.to_s.truncate(40)}" }.join(", ")
  end

  def tool_result_partial(message)
    name = message.respond_to?(:parent_tool_call) ? message.parent_tool_call&.name.to_s : ""
    partial_for(prefix: "messages/tool_results", name: name)
  end

  def tool_call_partial(tool_call)
    partial_for(prefix: "messages/tool_calls", name: tool_call.name.to_s)
  end

  private

  def partial_for(prefix:, name:)
    normalized = name.to_s.underscore.tr("-", "_")
    if normalized.present? && lookup_context.exists?(normalized, [ prefix ], true)
      "#{prefix}/#{normalized}"
    else
      "#{prefix}/default"
    end
  end
end
