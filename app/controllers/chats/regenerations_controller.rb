class Chats::RegenerationsController < ApplicationController
  include ChatScoped

  def create
    @chat.regenerate
    head :no_content
  end
end
