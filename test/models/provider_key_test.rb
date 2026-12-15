require "test_helper"

class ProviderKeyTest < ActiveSupport::TestCase
  test "keys are stripped, encrypted at rest and masked for display" do
    key = users(:one).provider_keys.create!(provider: "anthropic", api_key: " sk-ant-secret-1234\n")
    raw = ProviderKey.connection.select_value("SELECT api_key FROM provider_keys WHERE id = #{key.id}")

    assert_not_includes raw, "secret"
    assert_equal "••••1234", key.masked_key
  end

  test "every RubyLLM provider that needs only an API key can get one" do
    providers = Rails.configuration.x.llm_providers

    assert_includes providers.keys, "perplexity"
    assert_includes providers.keys, "cohere"
    assert_equal "xAI", providers["xai"]
    # These need cloud settings or are servers found as endpoints, not a key.
    assert_empty providers.keys & %w[azure bedrock vertexai ollama gpustack]
    assert users(:one).provider_keys.new(provider: "perplexity", api_key: "pplx-test").valid?
  end

  test "only known providers, one key each per user" do
    assert_not users(:one).provider_keys.new(provider: "nope", api_key: "x").valid?

    users(:one).provider_keys.create!(provider: "openai", api_key: "a")
    assert_not users(:one).provider_keys.new(provider: "openai", api_key: "b").valid?
    assert users(:two).provider_keys.new(provider: "openai", api_key: "b").valid?
  end
end
