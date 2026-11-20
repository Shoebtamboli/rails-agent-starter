class ChatResponseJob < ApplicationJob
  def perform(chat, content = nil, attachments = [])
    chat.respond(content, attachments)
  end
end
