class Message < ApplicationRecord
  acts_as_message
  has_many_attached :attachments

  # Not broadcasts_to: its background jobs can reach the page out of order.
  after_create_commit -> { broadcast_append_to chat }
  after_update_commit -> { broadcast_replace_to chat }
  after_destroy_commit -> { broadcast_remove_to chat }

  def broadcast_content(text)
    broadcast_update_to chat, target: "message_#{id}_content", content: ApplicationController.helpers.markdown(text)
  end
end
