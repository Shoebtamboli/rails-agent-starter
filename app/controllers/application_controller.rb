class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern
  stale_when_importmap_changes

  before_action :load_sidebar_chats

  private

  def load_sidebar_chats
    @sidebar_chats = Current.user.chats.order(created_at: :desc).limit(50).with_opener_content if authenticated?
  end
end
