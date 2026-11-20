class MessagesController < ApplicationController
  include ChatScoped, ComposerParams

  rate_limit to: Rails.configuration.x.llm[:messages_per_minute], within: 1.minute, by: -> { Current.user.id }, only: :create,
    with: -> { redirect_back_or_to root_path, alert: "You're sending messages too quickly. Wait a minute and try again." }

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
