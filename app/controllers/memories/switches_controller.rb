# Turns memory on or off for all of the user's chats. Off keeps what was saved.
class Memories::SwitchesController < ApplicationController
  def update
    Current.user.update!(memory_enabled: params.expect(:enabled))
    redirect_to memories_path, notice: Current.user.memory_enabled? ? "Memory is on." : "Memory is off. Nothing was deleted."
  end
end
