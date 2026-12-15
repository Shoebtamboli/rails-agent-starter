# Runs an agent for a user and streams the result to their page (agents/show), on a stream only
# they can subscribe to. The result isn't saved, and the input only reaches the queue encrypted;
# usage is recorded against the user.
# ponytail: no monthly-budget check, since the example agent runs on a local model. Check
# user.budget_reached? here before running agents on the app's priced keys.
class AgentRunJob < ApplicationJob
  def perform(user, slug, encrypted_input, run_id)
    agent = ApplicationAgent.find_by_slug(slug)
    input = ActiveRecord::Encryption.encryptor.decrypt(encrypted_input)
    result = RubyLLM.with_owner(user) { agent.result_for(input) }
    show(user, run_id, partial: "agents/result", locals: { result: })
  rescue RubyLLM::Error, RubyLLM::ModelNotFoundError, RubyLLM::ConfigurationError, Faraday::Error, JSON::ParserError, ArgumentError => error
    show(user, run_id, partial: "agents/notice", locals: { text: "The agent couldn't finish: #{error.message}" })
  end

  private

  def show(user, run_id, **)
    Turbo::StreamsChannel.broadcast_update_to(user, :agent_runs, run_id, target: "agent_run", **)
  end
end
