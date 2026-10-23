class ChatsController < ApplicationController
  before_action :set_chat, only: %i[show update destroy run_plan cancel regenerate]

  def index
    @chats = Current.user.chats.order(created_at: :desc).includes(:messages)
  end

  def new
    @chat = Current.user.chats.new
    @model_options = helpers.grouped_model_options(nil)

    # Nothing to pick yet: look for Ollama / LM Studio before showing setup.
    if @model_options.blank? && Rails.configuration.x.detect_local_models
      LlmEndpoint.sync_all(local_only: true)
      @model_options = helpers.grouped_model_options(nil)
    end
  end

  def create
    return redirect_to(new_chat_path, alert: "Type a message to start.") if message_content.blank?

    provider, model_id = composer_settings[:model].to_s.split(":", 2)
    @chat = Current.user.chats.create!(model: model_id.presence, provider: provider.presence)
    @chat.apply_settings(**composer_settings.except(:model))
    @chat.send_message(message_content, files: uploaded_files)
    redirect_to @chat
  end

  def show
    @approvals = @chat.paused_on_tools? ? @chat.prepare.pending_approvals : []
    @responding = @chat.responding?
  end

  # Rename. A blank title falls back to the first message.
  def update
    @chat.update!(title: Chat.clean_title(params.dig(:chat, :title)))
    redirect_to @chat
  end

  # Stop: the job notices at its next chunk and keeps what was written so far.
  def cancel
    @chat.cancel
    head :no_content
  end

  def regenerate
    @chat.regenerate! unless @chat.responding? || @chat.paused_on_tools?
    head :no_content
  end

  def destroy
    @chat.destroy!
    redirect_to new_chat_path, status: :see_other
  end

  # The user accepted the plan: switch to auto and let the model carry it out.
  def run_plan
    @chat.update!(mode: "auto")
    @chat.send_message("The plan is approved. Carry it out now.")
    redirect_to @chat
  end

  private

  def set_chat
    @chat = Current.user.chats.find(params[:id])
  end
end
