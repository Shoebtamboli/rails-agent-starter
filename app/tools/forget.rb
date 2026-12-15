# Deletes one of the chat user's memories, by the number shown beside it in the system prompt.
class Forget < ApplicationTool
  description "Deletes something you remember about the user, when they ask you to forget it or it's no longer true."
  parameter :id, type: :integer, description: "The number in brackets before the memory"

  def initialize(user)
    @user = user
    super()
  end

  def execute(id:)
    memory = @user.memories.find_by(id:)
    memory ? { forgot: memory.destroy!.content } : { error: "No memory has that number." }
  end
end
