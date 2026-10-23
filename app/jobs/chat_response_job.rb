class ChatResponseJob < ApplicationJob
  # With +content+ it sends a new user message; without, it continues the chat:
  # after tool approvals, or to regenerate the last reply.
  def perform(chat_id, content = nil, attachment_ids = [])
    chat = Chat.find(chat_id).prepare
    chat.update_column(:cancelled, false) # a Stop that arrived after the last reply must not cancel this one
    broadcast_status(chat, responding: true)

    RubyLLM.with_usage_owner(chat.user) do
      if content
        files = attachment_ids.map { |signed_id| ActiveStorage::Blob.find_signed!(signed_id) }
        chat.ask(content, with: files) { |chunk| stream(chat, chunk) }
      else
        chat.complete { |chunk| stream(chat, chunk) }
      end
    end

    ChatTitleJob.perform_later(chat.id) if chat.title.blank? && Rails.application.config_for(:llm)[:auto_title]
  rescue RubyLLM::CancelledError
    # RubyLLM drops the unsaved reply on Stop; keep what was already shown.
    chat.add_message(role: :assistant, content: @streamed) if @streamed.present?
  rescue => error
    Rails.error.report(error)
    Turbo::StreamsChannel.broadcast_append_to "chat_#{chat_id}",
      target: "messages", partial: "chats/error", locals: { error: }
  ensure
    broadcast_status(chat, responding: false) if chat
  end

  private

  def stream(chat, chunk)
    return if chunk.content.blank?

    message = chat.messages.last
    @streamed = +"" unless @streamed_message_id == message&.id
    @streamed_message_id = message&.id
    @streamed << chunk.content
    message&.broadcast_append_chunk(chunk.content)
  end

  def broadcast_status(chat, responding:)
    approvals = !responding && chat.paused_on_tools? ? chat.pending_approvals : []
    Turbo::StreamsChannel.broadcast_replace_to "chat_#{chat.id}",
      target: "chat_status", partial: "chats/status", locals: { chat:, approvals:, responding: }
  end
end
