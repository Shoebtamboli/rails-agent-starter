class Chats::PlanApprovalsController < ApplicationController
  include ChatScoped

  def create
    @chat.approve_plan
    redirect_to @chat
  end
end
