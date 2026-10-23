module ChatScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_chat
  end

  private

  def set_chat
    @chat = Current.user.chats.find(params[:chat_id])
  end
end
