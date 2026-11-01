class Message < ApplicationRecord
  acts_as_message
  has_many_attached :attachments

  scope :from_user, -> { where(role: "user") }

  # Not broadcasts_to: its background jobs can reach the page out of order.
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
end
