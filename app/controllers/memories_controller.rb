class MemoriesController < ApplicationController
  layout "settings"

  before_action :load_memories

  def index
    @memory = Memory.new
  end

  def create
    @memory = Current.user.memories.new(params.expect(memory: [ :content ]))
    if @memory.save
      redirect_to memories_path, notice: "Remembered."
    else
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    Current.user.memories.find(params[:id]).destroy!
    redirect_to memories_path, notice: "Forgotten.", status: :see_other
  end

  private

  def load_memories
    @memories = Memory.where(user: Current.user).order(created_at: :desc)
  end
end
