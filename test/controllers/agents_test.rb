require "test_helper"

class AgentsTest < ActionDispatch::IntegrationTest
  include RubyLLM::TestHelper

  setup { sign_in_as users(:one) }

  test "the Agents page lists each agent in app/agents, and says when one can't run here" do
    get agents_path
    assert_select "a[href=?]", agent_path("clinical_notes"), text: /Clinical notes.*Not set up/m

    register_medgemma
    with_ollama(up: false) do
      get agents_path
      assert_select "a[href=?]", agent_path("clinical_notes"), text: /Clinical notes.*Not set up/m
    end
    with_ollama(up: true) do
      get agents_path
      assert_select "a[href=?]", agent_path("clinical_notes"), text: /Clinical notes.*Ready/m
    end
    assert_select "nav ~ *, aside a[href=?]", agents_path
  end

  test "an agent's page subscribes to its run stream and can fill in an example" do
    register_medgemma
    with_ollama(up: true) { get agent_path("clinical_notes", example: 1) }

    assert_select "turbo-cable-stream-source"
    assert_select "textarea[name=input]", text: /diabetes review/
    assert_select "input[type=submit][value=Run]:not([disabled])"
  end

  test "an agent that can't run here explains how to set it up, with Run off" do
    get agent_path("clinical_notes")
    assert_select "p", text: /isn't installed or registered/
    assert_select "p", text: /ollama pull medgemma2:e4b/
    assert_select "input[type=submit][value=Run][disabled]"

    register_medgemma
    with_ollama(up: false) { get agent_path("clinical_notes") }
    assert_select "p", text: /ollama at .* isn't answering/
  end

  test "running queues the job and shows it working; empty input and bad run ids are refused" do
    run_id = SecureRandom.uuid

    assert_enqueued_jobs(1, only: AgentRunJob) do
      post agent_run_path("clinical_notes"), params: { input: " A note. ", run_id: }, as: :turbo_stream
    end
    assert_match(/is working/, response.body)

    _user, slug, encrypted, queued_run_id = ActiveJob::Arguments.deserialize(enqueued_jobs.last["arguments"])
    assert_equal [ "clinical_notes", run_id ], [ slug, queued_run_id ]
    assert_not_includes encrypted, "A note", "the queue only holds ciphertext"
    assert_equal "A note.", ActiveRecord::Encryption.encryptor.decrypt(encrypted)
    assert_not AgentRunJob.log_arguments?

    assert_no_enqueued_jobs { post agent_run_path("clinical_notes"), params: { input: " ", run_id: }, as: :turbo_stream }
    assert_match(/Paste some input/, response.body)

    post agent_run_path("clinical_notes"), params: { input: "x", run_id: "../other" }, as: :turbo_stream
    assert_response :bad_request

    get agent_path("missing")
    assert_response :not_found
  end

  test "the job streams the result to the user who ran it, as a table" do
    register_medgemma
    run_id = SecureRandom.uuid
    stub_replies({ summary: "Review.", diagnoses: [ { name: "<b>Asthma</b>", status: "active" } ], medications: [], allergies: [], follow_ups: [] }.to_json)

    broadcasts = capture_turbo_stream_broadcasts([ users(:one), :agent_runs, run_id ]) do
      AgentRunJob.perform_now(users(:one), "clinical_notes", encrypt("Asthma, well controlled."), run_id)
    end

    html = broadcasts.sole.to_html
    assert_includes html, "<th"
    assert_includes html, "&lt;b&gt;Asthma&lt;/b&gt;", "model output is escaped"
    assert_includes html, "Raw JSON"
  end

  test "a failed run shows why" do
    register_medgemma
    run_id = SecureRandom.uuid
    stub_replies RubyLLM::ServerError.new("model crashed")

    html = capture_turbo_stream_broadcasts([ users(:one), :agent_runs, run_id ]) do
      AgentRunJob.perform_now(users(:one), "clinical_notes", encrypt("A note."), run_id)
    end.sole.to_html
    assert_match(/couldn.t finish: model crashed/, html)
  end

  private

  def encrypt(text)
    ActiveRecord::Encryption.encryptor.encrypt(text)
  end

  # Pins whether the Ollama endpoint answers, so the result doesn't depend on this machine.
  def with_ollama(up:)
    endpoint = LlmEndpoint.new(name: "ollama", api_base: "http://localhost:11434/v1", local: true)
    endpoint.define_singleton_method(:reachable?) { up }
    original = LlmEndpoint.method(:find)
    LlmEndpoint.define_singleton_method(:find) { |name| name == "ollama" ? endpoint : original.call(name) }
    yield
  ensure
    LlmEndpoint.singleton_class.send(:remove_method, :find)
    LlmEndpoint.define_singleton_method(:find, original)
  end

  def register_medgemma
    RubyLLM::ActiveRecord::Model.create!(model_id: "medgemma2:e4b", provider: "openai", name: "medgemma2:e4b",
      capabilities: %w[streaming], modalities: { input: %w[text], output: %w[text] }, metadata: { endpoint: "ollama" })
    RubyLLM.models.load_from_store
  end
end
