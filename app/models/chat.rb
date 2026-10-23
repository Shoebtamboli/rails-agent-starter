class Chat < ApplicationRecord
  acts_as_chat
  include Configurable, Respondable, Summarizable, Titleable

  belongs_to :user

  before_destroy :keep_usage_history, prepend: true

  private

  # RubyLLM deletes a chat's usage rows with it; the user's usage totals must not shrink.
  def keep_usage_history
    ruby_llm_usages.update_all(chat_id: nil, chat_type: nil, message_id: nil, message_type: nil)
  end
end
