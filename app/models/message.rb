class Message < ApplicationRecord
  # Broadcasts itself below: RubyLLM's and broadcasts_to's background jobs can reach the page out of order.
  acts_as_message broadcasts: false

  scope :from_user, -> { where(role: "user") }
  # What people read in the chat: no tool results or system messages.
  scope :spoken, -> { where(role: %w[user assistant]) }
  # What the chat page reads for each message: its tool calls, the call it answers, and its files.
  scope :preloaded, -> { includes(:ruby_llm_tool_calls, :ruby_llm_parent_tool_call).with_attached_attachments }

  after_create_commit -> { broadcast_append_to chat }
  after_update_commit -> { broadcast_replace_to chat }
  after_destroy_commit -> { broadcast_remove_to chat }

  # Citation URLs come from outside the app: http(s) only.
  def web_sources
    citations.select { |citation| citation.url.to_s.match?(%r{\Ahttps?://}i) }.uniq(&:url).first(8)
  end

  def broadcast_content(text)
    broadcast_update_to chat, target: [ self, :content ], content: ApplicationController.helpers.markdown(text)
  end

  # Open while it streams; the finished message re-renders it closed.
  def broadcast_thinking(text)
    broadcast_replace_to chat, target: [ self, :thinking ], partial: "messages/thinking", locals: { message: self, text:, open: true }
  end
end
