require "test_helper"

# RubyLLM::TestHelper scripts the model's replies, so this runs the real loop (tool call, then a
# structured reply) without a provider or an API key.
class ActionItemsAgentTest < ActiveSupport::TestCase
  include RubyLLM::TestHelper

  test "checks today's date, then returns the action items as data" do
    items = [ { task: "Send the deck", owner: "Dana", due: "2026-12-18" }, { task: "Book the room", owner: "Sam", due: "" } ]
    stub_replies tool_call(:current_time), { items: }.to_json

    agent = ActionItemsAgent.new(model: "test-model", provider: :openai)
    reply = agent.ask("Dana will send the deck by Friday. Sam books the room.")

    assert_equal items.map(&:stringify_keys), reply.parsed["items"]
    assert agent.messages.any? { |message| message.role == :tool }, "it ran current_time"
  end

  test "its instructions, tool and schema come from app/prompts, app/tools and app/schemas" do
    chat = ActionItemsAgent.new(model: "test-model", provider: :openai).chat

    assert_includes chat.messages.first.content, "You extract action items"
    assert_equal [ :current_time ], chat.tools.keys
    assert_equal "ActionItemsSchema", chat.schema[:name]
  end
end
