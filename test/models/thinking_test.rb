require "test_helper"

class ThinkingTest < ActiveSupport::TestCase
  setup { users(:one).provider_keys.create!(provider: "anthropic", api_key: "sk-ant-test") }

  test "only models with a thinking control in the registry offer the switch" do
    assert Chat.thinking_supported?(RubyLLM.models.find("test-claude-thinking", provider: :anthropic))
    assert_not Chat.thinking_supported?(RubyLLM.models.find("test-claude", provider: :anthropic))
    assert_not Chat.thinking_supported?(RubyLLM.models.find("llama-test", provider: :openai))
    assert_not Chat.thinking_supported?(nil)
  end

  test "Think on asks the model to think; off leaves the request alone" do
    chat = users(:one).chats.create!(model: "test-claude-thinking", provider: "anthropic")
    chat.apply_settings(think: "1")
    assert chat.think?
    assert_equal({ effort: :medium }, chat.prepare.to_llm.thinking)

    chat.apply_settings(think: "0")
    assert_nil Chat.find(chat.id).prepare.to_llm.thinking
  end

  test "an effort level the model lists is sent; unknown or blank ones leave the model's default" do
    chat = users(:one).chats.create!(model: "test-claude-thinking", provider: "anthropic")

    chat.apply_settings(think: "1", think_effort: "low")
    assert_equal({ effort: :low }, chat.prepare.to_llm.thinking)

    chat.apply_settings(think_effort: "ultra")
    assert_nil chat.think_effort
    assert_equal({ effort: :medium }, Chat.find(chat.id).prepare.to_llm.thinking)

    chat.apply_settings(think_effort: "high")
    chat.apply_settings(think_effort: "")
    assert_nil chat.think_effort
  end

  test "it is ignored on models that can't think, so the request doesn't fail" do
    chat = users(:one).chats.create!(model: "test-claude", provider: "anthropic", think: true)
    assert_nil chat.prepare.to_llm.thinking
  end
end
