module Chat::Titleable
  extend ActiveSupport::Concern

  TITLE_PROMPT = "Write a title of 3 to 6 words for a conversation that starts with the message below. " \
                 "Reply with the title only, without quotes.\n\n"

  included do
    has_one :opener, -> { from_user.order(:id) }, class_name: "Message"

    normalizes :title, with: ->(title) { clean_title(title) }

    # Selects each chat's opening text for lists; preloading +opener+ would load every user message.
    scope :with_opener_content, -> {
      opener = Message.from_user.where(Message.arel_table[:chat_id].eq(arel_table[:id])).order(:id).limit(1).select(:content)
      select(arel_table[Arel.star], opener.arel.as("opener_content"))
    }
  end

  class_methods do
    def clean_title(text)
      text.to_s.lines.first.to_s.sub(/\A\W*title\s*:\s*/i, "").delete("\"*#`").squish.truncate(60).presence
    end
  end

  def display_title
    opening = has_attribute?(:opener_content) ? self[:opener_content] : opener&.content
    title.presence || opening&.truncate(40).presence || "New chat"
  end

  def generate_title_later
    ChatTitleJob.perform_later(self) if title.blank? && Rails.configuration.x.llm[:auto_title]
  end

  def generate_title
    if title.blank? && opener&.content.present?
      reply = RubyLLM.with_owner(user) { side_chat.ask(TITLE_PROMPT + opener.content.truncate(1_000)).content }
      update_title(self.class.clean_title(reply))
    end
  rescue RubyLLM::Error, Faraday::Error => error
    Rails.error.report(error, severity: :warning) # the chat keeps its fallback name
  end

  private

  def update_title(new_title)
    if new_title
      update!(title: new_title)
      broadcast_replace_to self, target: [ self, :title ], partial: "chats/title", locals: { chat: self }
      broadcast_replace_to self, target: [ self, :sidebar ], partial: "shared/sidebar_chat", locals: { chat: self, active: true }
    end
  end
end
