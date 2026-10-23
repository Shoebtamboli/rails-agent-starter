class MessagesController < ApplicationController
  def create
    @chat = Current.user.chats.find(params[:chat_id])

    # One reply at a time: a message sent while the model is still answering is ignored.
    if message_content.present? && !@chat.responding?
      @chat.apply_settings(**composer_settings)
      @chat.send_message(message_content, files: uploaded_files)
      @sent = true
    end

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @chat }
    end
  end
end
