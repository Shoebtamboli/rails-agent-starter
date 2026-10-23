class ChatResponseJob < ApplicationJob
  def perform(chat, content = nil, attachment_ids = [])
    chat.respond(content, attachment_ids)
  end
end
