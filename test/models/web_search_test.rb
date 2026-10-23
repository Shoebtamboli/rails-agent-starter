require "test_helper"

class WebSearchTest < ActiveSupport::TestCase
  test "hosted providers with search support it, your own servers don't" do
    assert WebSearch.supported?(RubyLLM.models.find("test-claude", provider: :anthropic))
    assert WebSearch.supported?(RubyLLM.models.find("test-model", provider: :openai))
    assert_not WebSearch.supported?(RubyLLM.models.find("llama-test", provider: :openai))
    assert_not WebSearch.supported?(nil)
  end

  test "an enabled toggle adds the provider's web search to the request" do
    users(:one).provider_keys.create!(provider: "anthropic", api_key: "sk-ant-test")
    chat = users(:one).chats.create!(model: "test-claude", provider: "anthropic")
    chat.apply_settings(web_search: "1")
    assert chat.web_search?
    assert_not_empty chat.prepare.to_llm.provider_tools

    chat.apply_settings(web_search: "0")
    assert_empty Chat.find(chat.id).prepare.to_llm.provider_tools
  end

  test "it is ignored on models that can't search" do
    chat = users(:one).chats.create!(model: "llama-test", provider: "openai", web_search: true)
    assert_empty chat.prepare.to_llm.provider_tools
  end
end
