class Chat < ApplicationRecord
  acts_as_chat
  include Configurable, Respondable, Searchable, Summarizable, Titleable

  belongs_to :user

  # Chats are addressed by this instead of their id, which would show how many chats the app has.
  has_secure_token :public_id

  def to_param
    public_id
  end
end
