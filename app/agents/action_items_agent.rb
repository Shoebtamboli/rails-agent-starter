# An example agent: turns notes into a list of action items, as structured data.
#
#   result = ActionItemsAgent.new.ask("Dana will send the deck by Friday. Sam books the room.")
#   result.parsed # => { "items" => [{ "task" => "Send the deck", "owner" => "Dana", "due" => "2026-12-18" }, ...] }
#
# It shows the pieces an agent is made of:
# - instructions: app/prompts/action_items_agent/instructions.txt.erb (found by the class name)
# - tools:        CurrentTime from app/tools, for times in other zones (today's date is in the instructions,
#                 because local models can't call tools while a schema constrains their reply)
# - schema:       ActionItemsSchema from app/schemas, so the reply is JSON
#
# It uses the app's default model (default_model in config/llm.yml); pass another with
# ActionItemsAgent.new(model: "claude-sonnet-5"). A model on your own server needs its endpoint:
#
#   context = RubyLLM.context { |config| LlmEndpoint.find("ollama").configure(config) }
#   ActionItemsAgent.new(model: "qwen3.5:9b", provider: :openai, context:)
#
# The chat it builds isn't saved. Call it from a job,
# a controller or the console; test it with RubyLLM::TestHelper (test/agents/action_items_agent_test.rb).
class ActionItemsAgent < ApplicationAgent
  tools CurrentTime
  schema ActionItemsSchema
end
