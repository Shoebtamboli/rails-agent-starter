class Chat < ApplicationRecord
  acts_as_chat
  include Configurable, Respondable, Searchable, Summarizable, Titleable

  belongs_to :user
end
