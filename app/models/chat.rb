class Chat < ApplicationRecord
  acts_as_chat
  include Configurable, Respondable, Summarizable, Titleable

  belongs_to :user
end
