# Lists the agents in app/agents, and shows one with a box to try it.
class AgentsController < ApplicationController
  def index
    @agents = ApplicationAgent.all
  end

  # Each page view gets its own run id, and subscribes to that run's stream before anything is sent.
  def show
    @agent = ApplicationAgent.find_by_slug(params[:slug]) or raise ActiveRecord::RecordNotFound
    @run_id = SecureRandom.uuid
    @input = @agent.example_input if params[:example]
  end
end
