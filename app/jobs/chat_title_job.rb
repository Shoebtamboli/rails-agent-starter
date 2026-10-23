# Names a chat after its first exchange with one short request to the chat's
# own model. Turn it off with `auto_title: false` in config/llm.yml.
class ChatTitleJob < ApplicationJob
  PROMPT = "Write a title of 3 to 6 words for a conversation that starts with the message below. " \
           "Reply with the title only, without quotes.\n\n"

  def perform(chat_id)
    chat = Chat.find(chat_id)
    opener = chat.messages.where(role: "user").order(:id).first&.content
    return if chat.title.present? || opener.blank?

    reply = RubyLLM.with_usage_owner(chat.user) { chat.side_chat.ask(PROMPT + opener.truncate(1_000)).content }
    return unless (title = Chat.clean_title(reply))

    chat.update!(title:)
    Turbo::StreamsChannel.broadcast_replace_to "chat_#{chat.id}", target: "chat_title_#{chat.id}", partial: "chats/title", locals: { chat: }
    Turbo::StreamsChannel.broadcast_replace_to "chat_#{chat.id}", target: "sidebar_chat_#{chat.id}",
      partial: "shared/sidebar_chat", locals: { chat:, active: true }
  rescue RubyLLM::Error, Faraday::Error => error
    Rails.logger.warn("Could not title chat #{chat_id}: #{error.message}") # the chat keeps its fallback name
  end
end
