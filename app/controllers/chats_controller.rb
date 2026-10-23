class ChatsController < ApplicationController
  before_action :set_chat, only: %i[show destroy run_plan]

  def index
    @chats = Current.user.chats.order(created_at: :desc).includes(:messages)
  end

  def new
    @chat = Current.user.chats.new
  end

  def create
    return redirect_to(new_chat_path, alert: "Type a message to start.") if message_content.blank?

    @chat = Current.user.chats.create!
    @chat.apply_settings(**composer_settings)
    @chat.send_message(message_content, files: uploaded_files)
    redirect_to @chat
  end

  def show
    @approvals = @chat.paused_on_tools? ? @chat.prepare.pending_approvals : []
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
