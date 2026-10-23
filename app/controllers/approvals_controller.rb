class ApprovalsController < ApplicationController
  include ChatScoped

  def update
    @chat.decide(params[:id], approved: params[:decision] == "approve")
    redirect_to @chat
  end
end
