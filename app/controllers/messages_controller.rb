class MessagesController < ApplicationController
  include ChatScoped

  def create
    if message_content.present? && !@chat.responding?
      @chat.apply_settings(**composer_settings)
      @chat.respond_later(message_content, files: uploaded_files)
      @sent = true
    end

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @chat }
    end
  end
end
