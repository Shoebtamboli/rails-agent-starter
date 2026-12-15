# The context popover's breakdown, loaded when the popover opens: measuring MCP tools connects to their servers.
class Chats::ContextsController < ApplicationController
  include ChatScoped

  rate_limit to: 20, within: 1.minute, by: -> { Current.user.id },
    with: -> { head :too_many_requests }

  def show
    @breakdown = ContextBreakdown.new(@chat.prepare)
    render layout: false
  end
end
