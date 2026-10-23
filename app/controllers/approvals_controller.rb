class ApprovalsController < ApplicationController
  def update
    chat = Current.user.chats.find(params[:chat_id]).prepare
    pending = chat.pending_approvals.to_a
    tool_call = pending.find { |record| record.id == params[:id].to_i } or raise ActiveRecord::RecordNotFound

    params[:decision] == "approve" ? chat.approve(tool_call) : chat.deny(tool_call)

    # Resume once every paused call has a decision.
    ChatResponseJob.perform_later(chat.id) if pending.size == 1
    redirect_to chat
  end
end
