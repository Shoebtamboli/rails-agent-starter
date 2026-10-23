class ChatResponseJob < ApplicationJob
  # With +content+ it sends a new user message; without, it continues a chat
  # that paused for tool approvals.
  def perform(chat_id, content = nil, attachment_ids = [])
    chat = Chat.find(chat_id).prepare

    RubyLLM.with_usage_owner(chat.user) do
      if content
        files = attachment_ids.map { |signed_id| ActiveStorage::Blob.find_signed!(signed_id) }
        chat.ask(content, with: files) { |chunk| stream(chat, chunk) }
      else
        chat.complete { |chunk| stream(chat, chunk) }
      end
    end
  rescue => error
    Rails.error.report(error)
    Turbo::StreamsChannel.broadcast_append_to "chat_#{chat_id}",
      target: "messages", partial: "chats/error", locals: { error: }
  ensure
    if chat
      Turbo::StreamsChannel.broadcast_replace_to "chat_#{chat_id}",
        target: "chat_status", partial: "chats/status",
        locals: { chat:, approvals: chat.paused_on_tools? ? chat.pending_approvals : [] }
    end
  end

  private

  def stream(chat, chunk)
    chat.messages.last&.broadcast_append_chunk(chunk.content) if chunk.content.present?
  end
end
