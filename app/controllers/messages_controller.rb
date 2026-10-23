class MessagesController < ApplicationController
  def create
    @chat = Current.user.chats.find(params[:chat_id])

    if message_content.present?
      @chat.apply_settings(**composer_settings)
      @chat.send_message(message_content, files: uploaded_files)
    end

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @chat }
    end
  end
end
