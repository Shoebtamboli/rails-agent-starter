module Chat::Titleable
  extend ActiveSupport::Concern

  TITLE_PROMPT = "Write a title of 3 to 6 words for a conversation that starts with the message below. " \
                 "Reply with the title only, without quotes.\n\n"

  class_methods do
    def clean_title(text)
      text.to_s.lines.first.to_s.sub(/\A\W*title\s*:\s*/i, "").delete("\"*#`").squish.truncate(60).presence
    end
  end

  def generate_title_later
    ChatTitleJob.perform_later(self) if title.blank? && Rails.application.config_for(:llm)[:auto_title]
  end

  def generate_title
    opener = messages.where(role: "user").order(:id).first&.content

    if title.blank? && opener.present?
      reply = RubyLLM.with_usage_owner(user) { side_chat.ask(TITLE_PROMPT + opener.truncate(1_000)).content }
      update_title(self.class.clean_title(reply))
    end
  rescue RubyLLM::Error, Faraday::Error => error
    Rails.logger.warn("Could not title chat #{id}: #{error.message}")
  end

  private

  def update_title(new_title)
    if new_title
      update!(title: new_title)
      broadcast_replace_to self, target: "chat_title_#{id}", partial: "chats/title", locals: { chat: self }
      broadcast_replace_to self, target: "sidebar_chat_#{id}", partial: "shared/sidebar_chat", locals: { chat: self, active: true }
    end
  end
end
