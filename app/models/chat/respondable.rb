module Chat::Respondable
  extend ActiveSupport::Concern

  class BudgetExceeded < StandardError; end

  PLAN_APPROVED = "The plan is approved. Carry it out now."
  STREAM_INTERVAL = 0.1 # seconds between re-rendering a streaming reply
  CODE_OUTPUT_LINES = 20 # last lines of a running run_code shown under its code

  def respond_later(content = nil, files: [])
    blobs = files.map do |file|
      ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename, content_type: file.content_type)
    end
    ChatResponseJob.perform_later(self, content, blobs)
  end

  # Without +content+ it continues the chat: after approvals, or to regenerate a reply.
  def respond(content = nil, attachments = [])
    raise BudgetExceeded, budget_exceeded_message if over_budget?

    broadcast_status(responding: true)

    RubyLLM.with_owner(user) do
      summarize_if_nearly_full
      prepare
      watch_code_runs

      if content
        ask(content, with: attachments) { |chunk| stream(chunk) }
      else
        complete { |chunk| stream(chunk) }
      end
    end

    generate_title_later
  rescue BudgetExceeded => error
    broadcast_error(error, title: "Monthly limit reached")
  rescue RubyLLM::CancelledError
    add_message(role: :assistant, content: @streamed_text) if @streamed_text.present?
  rescue RubyLLM::ToolRoundLimitError
    rounds = Rails.configuration.x.llm[:tool_rounds]
    broadcast_error(RubyLLM::ToolRoundLimitError.new("The model called tools #{rounds} times in a row without finishing its answer. " \
                                                     "Send a message, such as “continue”, to let it go on."), title: "Paused after #{rounds} tool rounds")
  rescue => error
    Rails.error.report(error)
    broadcast_error(error)
  ensure
    broadcast_status(responding: false)
  end

  # Decisions, plan approval and regeneration lock the chat, so a double click or two tabs
  # can't both pass the check and start two replies. The reply is enqueued after the lock
  # commits, so its job sees the change.

  # +question_id+ is an approval question's id: its tool call's id from the provider.
  def decide(question_id, approved:)
    last_one = with_lock do
      pending = open_approvals
      question = pending.find { |approval| approval.id == question_id } or raise ActiveRecord::RecordNotFound

      approved ? approve(question) : decline(question)
      pending.one?
    end
    respond_later if last_one
  end

  def approve_plan
    approved = with_lock { auto! if plan_ready? }
    respond_later(PLAN_APPROVED) if approved
  end

  # Replaces the last reply. Without one, there is nothing to regenerate.
  def regenerate
    regenerating = with_lock do
      last_question = messages.from_user.order(:id).last

      if last_question && last_reply && !responding? && !paused_on_tools?
        messages.where(id: last_question.id.next..).destroy_all
        true
      end
    end
    respond_later if regenerating
  end

  def over_budget?
    endpoint.nil? && user.budget_reached? && !user.provider_keys.exists?(provider:)
  end

  # Read from the tool call rows, so it doesn't rebuild the chat's tools or connect to its MCP servers.
  def open_approvals
    pending_questions.select(&:approval?)
  end

  def paused_on_tools?
    reply = last_reply
    reply.present? && reply.ruby_llm_tool_calls.any? { |tool_call| tool_call.result_id.nil? }
  end

  def plan_ready?
    plan? && last_reply&.content.present? && !paused_on_tools?
  end

  # An empty assistant placeholder means a reply is still being written.
  def responding?
    reply = last_reply
    reply.present? && reply.content.blank? && reply.created_at > 10.minutes.ago && !paused_on_tools?
  end

  # A new chat whose first reply is queued, or still connecting to its connectors: nothing is saved
  # yet, so responding? can't tell. Only for what the page shows, as a run that fails here leaves no trace.
  def starting?
    created_at > 10.seconds.ago && messages.none? && !over_budget?
  end

  private

  # Not broadcast_append_to: it would also pass the partial a chat: local, which _error doesn't take.
  def broadcast_error(error, title: "Something went wrong")
    Turbo::StreamsChannel.broadcast_append_to self, target: "messages", partial: "chats/error", locals: { error:, title: }
  end

  def budget_exceeded_message
    "You've used this month's #{ActiveSupport::NumberHelper.number_to_currency(user.monthly_budget)} limit on the app's API keys. " \
      "It resets on #{user.budget_resets_on.to_fs(:long)}. To keep going now, add your own key in Settings → Models " \
      "or pick a model on your own server."
  end

  def last_reply
    last = messages.order(:id).last
    last if last&.role.to_s == "assistant"
  end

  # Shows the reply as it streams: its thinking first, then its text once that starts.
  def stream(chunk)
    text, thought = chunk.content.to_s, chunk.thinking&.text.to_s
    return if text.empty? && thought.empty? # not blank?: a "\n\n" chunk separates paragraphs

    reply = messages.last
    if @streamed_reply_id != reply&.id
      @streamed_reply_id, @streamed_text, @streamed_thinking, @streamed_at = reply&.id, +"", +"", nil
    end
    @streamed_text << text
    @streamed_thinking << thought

    now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    if @streamed_at.nil? || now - @streamed_at >= STREAM_INTERVAL
      @streamed_at = now
      @streamed_text.empty? ? reply&.broadcast_thinking(@streamed_thinking) : reply&.broadcast_content(@streamed_text)
    end
  end

  # While run_code works, its last lines of output show under its code; they clear when its result
  # arrives, which shows the full output. ponytail: assumes tools run one at a time (RubyLLM's default).
  def watch_code_runs
    return if @code_output

    @code_output = {}
    after_tool_progress { |tool_call, progress| show_code_output(tool_call.id, progress.message) if tool_call.name == "run_code" }
    after_tool_result { |_result| clear_code_output }
  end

  def show_code_output(tool_call_id, line)
    output = (@code_output[tool_call_id] ||= { lines: [], shown_at: nil })
    output[:lines] = (output[:lines] << line.to_s).last(CODE_OUTPUT_LINES)

    now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    return if output[:shown_at] && now - output[:shown_at] < STREAM_INTERVAL

    output[:shown_at] = now
    broadcast_update_to self, target: "run_output_#{tool_call_id}", content: ERB::Util.html_escape(output[:lines].join("\n"))
  end

  def clear_code_output
    @code_output.each_key { |id| broadcast_update_to self, target: "run_output_#{id}", content: "" }.clear
  end

  def broadcast_status(responding:)
    approvals = responding ? [] : open_approvals
    broadcast_replace_to self, target: "chat_status", partial: "chats/status", locals: { chat: self, approvals:, responding: }
    broadcast_replace_to self, target: "chat_context", partial: "chats/context", locals: { chat: self } unless responding
  end
end
