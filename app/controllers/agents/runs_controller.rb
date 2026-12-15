# Starts an agent run in the background. The result streams to the page that asked for it.
class Agents::RunsController < ApplicationController
  MAX_INPUT = 20_000 # characters

  # Each run calls a model.
  rate_limit to: 10, within: 1.minute, by: -> { Current.user.id },
    with: -> { render turbo_stream: turbo_stream.update("agent_run", html: "Too many runs. Wait a minute and try again."), status: :too_many_requests }

  def create
    agent = ApplicationAgent.find_by_slug(params[:agent_slug]) or raise ActiveRecord::RecordNotFound
    run_id = params[:run_id].to_s
    input = params[:input].to_s.strip
    raise ActionController::BadRequest, "bad run id" unless run_id.match?(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/)

    if input.empty? || input.size > MAX_INPUT
      return render turbo_stream: turbo_stream.update("agent_run", partial: "agents/notice", locals: { text: "Paste some input, up to #{MAX_INPUT.to_fs(:delimited)} characters." })
    end

    # Encrypted, since the job queue keeps its arguments in the database until finished jobs are cleared.
    AgentRunJob.perform_later(Current.user, agent.slug, ActiveRecord::Encryption.encryptor.encrypt(input), run_id)
    render turbo_stream: turbo_stream.update("agent_run", partial: "agents/running", locals: { agent: })
  end
end
