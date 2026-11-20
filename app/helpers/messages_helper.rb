module MessagesHelper
  MARKDOWN = Redcarpet::Markdown.new(
    Redcarpet::Render::HTML.new(filter_html: true, safe_links_only: true, hard_wrap: true, link_attributes: { target: "_blank", rel: "noopener" }),
    fenced_code_blocks: true, tables: true, autolink: true, strikethrough: true, no_intra_emphasis: true
  )

  def markdown(text)
    return "" if text.blank?

    MARKDOWN.render(text).html_safe
  end

  def tool_call_arguments(tool_call)
    tool_call.arguments.map { |key, value| "#{key}: #{value.to_s.truncate(40)}" }.join(", ")
  end

  # Shown inline; anything else a run returns (SVG included, which can carry scripts) is a download link.
  INLINE_IMAGE_TYPES = %w[image/png image/jpeg image/gif image/webp].freeze

  # run_code's result: exit_code, stdout, stderr, files. Empty when it isn't that JSON.
  def code_run(message)
    result = JSON.parse(message.content.to_s)
    result.is_a?(Hash) ? result : {}
  rescue JSON::ParserError
    {}
  end

  def code_run_label(run)
    [ "Output", ("exit #{run["exit_code"]}" if run.key?("exit_code")), ("timed out" if run["timed_out"]) ].compact.join(" · ")
  end

  def code_run_output(run, message)
    [ run["stdout"], run["stderr"] ].compact_blank.join("\n").presence || message.content.presence || "(no output)"
  end

  def inline_image?(file)
    file.content_type.in?(INLINE_IMAGE_TYPES)
  end

  # An approval card's heading and body: run_code's code as written, other tools' arguments as JSON.
  def approval_details(tool_call)
    arguments = tool_call.arguments.to_h.stringify_keys

    if tool_call.name == "run_code"
      [ "run_code · #{arguments["language"]}", arguments["code"] ]
    else
      [ tool_call.name, JSON.pretty_generate(arguments) ]
    end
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
