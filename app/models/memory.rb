# One short fact a user's chats keep about them, sent with every chat while memory is on
# (Chat#instructions). The model saves them with the remember tool; users see, add and delete
# them in Settings → Memory.
class Memory < ApplicationRecord
  MAX_PER_USER = 100 # every one is sent with every request

  belongs_to :user

  normalizes :content, with: ->(text) { text.squish }
  validates :content, presence: true, length: { maximum: 300 }, uniqueness: { scope: :user_id, case_sensitive: false, message: "is already remembered" }
  validate :within_limit, on: :create

  private

  def within_limit
    errors.add(:base, "Memory is full (#{MAX_PER_USER}). Forget something first.") if user && user.memories.count >= MAX_PER_USER
  end
end
