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
    chat = travel_to(Date.new(2026, 12, 15)) { ActionItemsAgent.new(model: "test-model", provider: :openai).chat }

    assert_includes chat.messages.first.content, "You extract action items"
    # Local models can't call tools while a schema constrains their output, so the date is given up front.
    assert_includes chat.messages.first.content, "Today is Tuesday, 2026-12-15"
    assert_equal [ :current_time ], chat.tools.keys
    assert_equal "ActionItemsSchema", chat.schema[:name]
  end
end
