require "test_helper"

class LlmEndpointTest < ActiveSupport::TestCase
  test "Ollama and LM Studio are always known endpoints" do
    assert LlmEndpoint.find("ollama").local?
    assert LlmEndpoint.find("lm-studio").local?
  end

  test "instructions are sent in the system role, which local servers understand" do
    config = RubyLLM.context { |settings| LlmEndpoint.find("ollama").configure(settings) }.config
    assert config.openai_use_system_role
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

  test "sync reads each model's real capabilities from Ollama" do
    endpoint = with_models(LlmEndpoint.find("ollama"), [ { "id" => "gemma-test" }, { "id" => "embed-test" }, { "id" => "plain-test" } ])
    endpoint.define_singleton_method(:http) do
      FakeHttp.new({
        "gemma-test" => { "capabilities" => %w[completion vision], "model_info" => { "gemma3.context_length" => 131_072 } },
        "embed-test" => { "capabilities" => %w[embedding] }
      })
    end

    endpoint.sync!
    RubyLLM.models.load_from_store

    gemma = RubyLLM.models.find("gemma-test", provider: :openai)
    assert_not gemma.supports?(:function_calling), "Ollama said no tools"
    assert gemma.supports?(:vision)
    assert_equal 131_072, gemma.context_window
    assert_equal :embedding, RubyLLM.models.find("embed-test", provider: :openai).type, "embedding models stay out of the chat picker"
    assert RubyLLM.models.find("plain-test", provider: :openai).supports?(:function_calling), "no details: assume tools work"
  end

  private

  # Answers /api/show the way Ollama does; anything unknown is a 404.
  FakeHttp = Struct.new(:details) do
    def post(_url, body, _headers)
      found = details[JSON.parse(body)["model"]]
      Struct.new(:success?, :body).new(!found.nil?, found.to_json)
    end
  end

  def with_models(endpoint, models)
    endpoint.tap { |e| e.define_singleton_method(:fetch_models) { models } }
  end
end
