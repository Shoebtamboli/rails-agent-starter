require "test_helper"

class LlmEndpointTest < ActiveSupport::TestCase
  test "Ollama and LM Studio are always known endpoints" do
    assert LlmEndpoint.find("ollama").local?
    assert LlmEndpoint.find("lm-studio").local?
  end

  test "sync registers listed models and hides ones the server dropped" do
    endpoint = with_models(LlmEndpoint.find("ollama"), [ { "id" => "qwen-test", "context_length" => 8192 } ])

    assert_equal 1, endpoint.sync!
    added = RubyLLM::ActiveRecord::Model.find_by!(model_id: "qwen-test")
    assert_equal "ollama", added.metadata["endpoint"]
    assert_equal 8192, added.context_window
    assert_not_nil ruby_llm_models(:ollama_model).reload.unlisted_at, "llama-test is no longer listed"
  end

  test "an unreachable server's models are hidden from the picker" do
    endpoint = LlmEndpoint.find("ollama")
    endpoint.define_singleton_method(:fetch_models) { raise Faraday::ConnectionFailed, "refused" }
    original_all = LlmEndpoint.method(:all)
    LlmEndpoint.define_singleton_method(:all) { [ endpoint ] }

    assert_equal({ endpoint => nil }, LlmEndpoint.sync_all)
    assert_not_nil ruby_llm_models(:ollama_model).reload.unlisted_at
  ensure
    LlmEndpoint.define_singleton_method(:all, original_all)
  end

  private

  def with_models(endpoint, models)
    endpoint.tap { |e| e.define_singleton_method(:fetch_models) { models } }
  end
end
