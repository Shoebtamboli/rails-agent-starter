module Chat::Respondable
  extend ActiveSupport::Concern

  class BudgetExceeded < StandardError; end

  PLAN_APPROVED = "The plan is approved. Carry it out now."
  STREAM_INTERVAL = 0.1 # seconds between re-rendering a streaming reply

  def respond_later(content = nil, files: [])
    blobs = files.map do |file|
      ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename, content_type: file.content_type)
    end
    ChatResponseJob.perform_later(self, content, blobs.map(&:signed_id))
  end

  # Without +content+ it continues the chat: after approvals, or to regenerate a reply.
  def respond(content = nil, attachment_ids = [])
    raise BudgetExceeded, budget_exceeded_message if over_budget?

    update_column(:cancelled, false) # a Stop that arrived after the previous reply
    broadcast_status(responding: true)

    RubyLLM.with_usage_owner(user) do
      summarize_if_nearly_full
      prepare

      if content
        ask(content, with: attachment_ids.map { |id| ActiveStorage::Blob.find_signed!(id) }) { |chunk| stream(chunk) }
      else
        complete { |chunk| stream(chunk) }
      end
    end

    generate_title_later
  rescue BudgetExceeded => error
    broadcast_error(error, title: "Monthly limit reached")
  rescue RubyLLM::CancelledError
    add_message(role: :assistant, content: @streamed_text) if @streamed_text.present?
  rescue => error
    Rails.error.report(error)
    broadcast_error(error)
  ensure
    broadcast_status(responding: false)
  end

  def decide(tool_call_id, approved:)
    pending = prepare.pending_approvals.to_a
    tool_call = pending.find { |record| record.id == tool_call_id.to_i } or raise ActiveRecord::RecordNotFound

    approved ? approve(tool_call) : deny(tool_call)
    respond_later if pending.one?
  end

  def approve_plan
    if plan_ready?
      update!(mode: "auto")
      respond_later(PLAN_APPROVED)
    end
  end

  def regenerate
    last_question = messages.where(role: "user").order(:id).last

    if last_question && !responding? && !paused_on_tools?
      messages.where("id > ?", last_question.id).destroy_all
      respond_later
    end
  end

  def over_budget?
    user.monthly_budget.present? && endpoint.nil? && !user.provider_keys.exists?(provider:) && user.monthly_spend >= user.monthly_budget
  end

  def open_approvals
    paused_on_tools? ? prepare.pending_approvals : []
  end

  def paused_on_tools?
    reply = last_reply
    reply.present? && reply.ruby_llm_tool_calls.any? { |tool_call| tool_call.result_id.nil? }
  end

  def plan_ready?
    mode == "plan" && last_reply&.content.present? && !paused_on_tools?
  end

  # An empty assistant placeholder means a reply is still being written.
  def responding?
    reply = last_reply
    reply.present? && reply.content.blank? && reply.created_at > 10.minutes.ago && !paused_on_tools?
  end

  private

  # Not broadcast_append_to: it would also pass the partial a chat: local, which _error doesn't take.
  def broadcast_error(error, title: "Something went wrong")
    Turbo::StreamsChannel.broadcast_append_to self, target: "messages", partial: "chats/error", locals: { error:, title: }
  end

  def budget_exceeded_message
    "You've used this month's #{ActiveSupport::NumberHelper.number_to_currency(user.monthly_budget)} limit on the app's API keys. " \
      "It resets on #{Date.current.next_month.beginning_of_month.to_fs(:long)}. To keep going now, add your own key in Settings → Models " \
      "or pick a model on your own server."
  end

  def last_reply
    last = messages.order(:id).last
    last if last&.role.to_s == "assistant"
  end

  def stream(chunk)
    unless chunk.content.to_s.empty? # not blank?: a "\n\n" chunk separates paragraphs
      reply = messages.last
      if @streamed_reply_id != reply&.id
        @streamed_reply_id, @streamed_text, @streamed_at = reply&.id, +"", nil
      end
      @streamed_text << chunk.content

      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      if @streamed_at.nil? || now - @streamed_at >= STREAM_INTERVAL
        @streamed_at = now
        reply&.broadcast_content(@streamed_text)
      end
    end
  end

  def broadcast_status(responding:)
    approvals = responding ? [] : open_approvals
    broadcast_replace_to self, target: "chat_status", partial: "chats/status", locals: { chat: self, approvals:, responding: }
    broadcast_replace_to self, target: "chat_context", partial: "chats/context", locals: { chat: self } unless responding
  end
end
