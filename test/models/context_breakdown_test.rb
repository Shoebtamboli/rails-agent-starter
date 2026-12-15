require "test_helper"

class ContextBreakdownTest < ActiveSupport::TestCase
  setup do
    # test-model: a 1,000-token window; summarize_at 0.75 keeps 250 free.
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true, skill_names: [ "timekeeper" ])
    @chat.messages.create!(role: :user, content: "x" * 400)
    @chat.messages.create!(role: :assistant, content: "y" * 400)
  end

  test "before any reply, parts are estimated from their text" do
    breakdown = ContextBreakdown.new(@chat.prepare)
    parts = breakdown.parts.index_by(&:label)

    assert_not breakdown.measured?
    assert_equal 200, parts["Messages"].tokens # 800 characters
    assert parts["Tools"].tokens.positive?, "the timekeeper skill's tool"
    assert parts["System prompt"].tokens.positive?, "the skill's instructions"
    assert_nil parts["MCP tools"], "no connectors"
    assert_equal breakdown.parts.sum(&:tokens), breakdown.used
    assert_equal 250, breakdown.summarize_buffer
    assert_equal 1_000 - breakdown.used - 250, breakdown.free
  end

  test "after a reply, the parts add up to the provider's own count" do
    RubyLLM::ActiveRecord::Usage.create!(owner: users(:one), chat: @chat, operation: "chat", provider: "openai",
      model: "test-model", status: "succeeded", input_tokens: 500, output_tokens: 100)
    breakdown = ContextBreakdown.new(@chat.prepare)

    assert breakdown.measured?
    assert_equal 600, breakdown.used
    assert_in_delta 600, breakdown.parts.sum(&:tokens), breakdown.parts.size # rounding
    assert_equal 60.0, breakdown.percent(600)
  end

  test "messages already summarized aren't counted, and the summary is" do
    @chat.update!(context_summary: "z" * 80, summarized_through_id: @chat.messages.first.id)
    parts = ContextBreakdown.new(@chat.prepare).parts.index_by(&:label)

    assert_equal 100, parts["Messages"].tokens
    assert_equal 20, parts["Summary"].tokens
  end
end
