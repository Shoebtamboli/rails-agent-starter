require "test_helper"

class ModelSetupTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "with no model available, new chat shows the setup card instead of the composer" do
    ruby_llm_models(:ollama_model).update!(unlisted_at: Time.current)
    RubyLLM.models.load_from_store

    without_server_keys do
      get new_chat_path
      assert_includes response.body, "Connect a model to start"
      assert_not_includes response.body, 'id="composer"'
    end
  end

  test "saving an API key makes that provider's models selectable right away" do
    without_server_keys do
      post provider_keys_path, params: { provider_key: { provider: "anthropic", api_key: "sk-ant-test" } }
      assert_redirected_to models_path

      get new_chat_path
      assert_includes response.body, 'value="anthropic:test-claude"'
    end
  end

  test "a user's key is applied to their chats only" do
    users(:one).provider_keys.create!(provider: "anthropic", api_key: "sk-ant-mine")
    mine = users(:one).chats.create!(model: "test-claude", provider: "anthropic")
    theirs = users(:two).chats.create!(model: "test-model", provider: "openai")

    assert_equal "sk-ant-mine", mine.prepare.context.config.anthropic_api_key
    assert_not_equal "sk-ant-mine", theirs.prepare.context.config.anthropic_api_key
  end

  test "endpoint models are routed to their server" do
    chat = users(:one).chats.create!(model: "llama-test", provider: "openai")
    assert_equal LlmEndpoint::LOCAL["ollama"], chat.prepare.context.config.openai_api_base
  end

  test "keys can be removed, but not another user's" do
    other = users(:two).provider_keys.create!(provider: "openai", api_key: "theirs")
    delete provider_key_path(other)
    assert_response :not_found
  end

  private

  def without_server_keys
    original = RubyLLM.config.openai_api_key
    RubyLLM.config.openai_api_key = nil
    yield
  ensure
    RubyLLM.config.openai_api_key = original
  end
end
