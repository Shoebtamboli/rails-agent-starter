class ChatTitleJob < ApplicationJob
  def perform(chat)
    chat.generate_title
  end
end
