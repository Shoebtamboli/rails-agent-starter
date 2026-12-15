require "test_helper"

class ChatTest < ActiveSupport::TestCase
  setup do
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
  end

  test "auto mode registers skill tools as they are" do
    @chat.update!(skill_names: [ "timekeeper" ])

    tool = registered_tools.fetch(:current_time)
    assert_not tool.requires_approval?
  end

  test "manual mode gates every tool behind approval under the same name" do
    @chat.update!(skill_names: [ "timekeeper" ], mode: "manual")

    tool = registered_tools.fetch(:current_time)
    assert tool.requires_approval?
    assert_not CurrentTime.requires_approval?, "the shared tool class must stay untouched"
    assert Class.new(CurrentTime).read_only?, "subclasses of a read-only tool stay read-only"
  end

  test "plan mode keeps only read-only tools and adds plan instructions" do
    write_tool = Class.new(ApplicationTool) { def self.name = "WriteThing" }
    mixed_skill = Data.define(:instructions, :tools).new("Mixed skill", [ CurrentTime, write_tool ])

    with_skills([ mixed_skill ]) do
      @chat.update!(mode: "plan")
      assert_equal [ :current_time ], registered_tools.keys
    end

    system_prompt = @chat.to_llm.messages.select { |message| message.role == :system }.map(&:content).join
    assert_includes system_prompt, "plan mode"
  end

  test "the user's instructions from Preferences go with every chat" do
    @chat.user.update!(custom_instructions: "Answer in French.")

    system_prompt = @chat.prepare.to_llm.messages.select { |message| message.role == :system }.map(&:content).join
    assert_includes system_prompt, "Answer in French."
  end

  test "apply_settings ignores unknown skills, connectors and modes" do
    @chat.apply_settings(mode: "yolo", skill_names: [ "concise", "missing" ], connector_ids: [ "999" ])

    assert_equal "auto", @chat.mode
    assert_equal [ "concise" ], @chat.skill_names
    assert_empty @chat.connector_ids
  end

  test "a fresh chat is not waiting on tools" do
    assert_not @chat.paused_on_tools?
    assert_not @chat.plan_ready?
  end

  test "a model that can't call tools gets none, and the chat says so" do
    chat = users(:one).chats.create!(model: "small-test", provider: "openai")
    chat.update!(skill_names: [ "timekeeper" ])

    assert_empty chat.prepare.to_llm.tools
    assert_equal [ "Timekeeper" ], chat.tools_switched_off
    assert_empty @chat.tools_switched_off, "test-model supports tools"
  end

  test "clean_title turns a model reply into a short title" do
    assert_equal "Lisbon Food and History Trip", Chat.clean_title("Title: \"Lisbon Food and History Trip\"\nHope that helps!")
    assert_equal "Azure Blob Tiers", Chat.clean_title("**Azure Blob Tiers**")
    assert_nil Chat.clean_title("   ")
    assert_operator Chat.clean_title("word " * 40).length, :<=, 60
  end

  test "context fill comes from the last request's tokens" do
    assert_nil @chat.context_fill, "no reply yet"

    record_usage(input_tokens: 600, cache_read_tokens: 100, output_tokens: 50)
    assert_equal 750, @chat.context_tokens
    assert_in_delta 0.75, @chat.context_fill
  end

  test "below the threshold nothing is summarized" do
    @chat.messages.create!(role: :user, content: "Hi")
    @chat.messages.create!(role: :assistant, content: "Hello")
    @chat.messages.create!(role: :user, content: "Again")
    record_usage(input_tokens: 100)

    @chat.summarize_if_nearly_full
    assert_not @chat.summarized?
  end

  test "near the limit older turns become a summary and stop being sent" do
    old_question = @chat.messages.create!(role: :user, content: "My name is Ada.")
    old_reply = @chat.messages.create!(role: :assistant, content: "Hi Ada!")
    @chat.messages.create!(role: :user, content: "What's my name?")
    record_usage(input_tokens: 800)

    sent = nil
    with_side_chat(->(text) { sent = text; "The user is Ada." }) { @chat.summarize_if_nearly_full }

    assert_includes sent, "user: My name is Ada."
    assert_equal old_reply.id, @chat.summarized_through_id
    assert_equal 3, @chat.messages.count, "the transcript keeps every message"

    llm_messages = @chat.prepare.to_llm.messages
    assert_equal [ "What's my name?" ], llm_messages.select { |m| m.role == :user }.map(&:content)
    assert_includes llm_messages.find { |m| m.role == :system }.content, "The user is Ada."
    assert_not_includes llm_messages.map(&:content), old_question.content
  end

  test "chat lists are named after the opening message without loading every message" do
    @chat.messages.create!(role: :user, content: "Plan a trip to Lisbon")
    @chat.messages.create!(role: :user, content: "And Porto too")
    titled = users(:one).chats.create!(model: "test-model", provider: "openai", title: "Named")

    chats = users(:one).chats.with_opener_content.index_by(&:id)
    assert_no_queries { assert_equal "Plan a trip to Lisbon", chats[@chat.id].display_title }
    assert_equal "Named", chats[titled.id].display_title
    assert_equal "Plan a trip to Lisbon", Chat.find(@chat.id).display_title, "a single chat still finds its opener"
  end

  test "a title comes from the opening message, cleaned up" do
    @chat.messages.create!(role: :user, content: "Plan a trip to Lisbon")

    assert_turbo_stream_broadcasts(@chat, count: 2) do
      with_side_chat(->(_) { "Title: **Lisbon Trip Plan**" }) { @chat.generate_title }
    end
    assert_equal "Lisbon Trip Plan", @chat.title
  end

  test "new messages reach the page right away, in order" do
    broadcasts = capture_turbo_stream_broadcasts(@chat) do
      @chat.messages.create!(role: :user, content: "Question")
      @chat.messages.create!(role: :assistant, content: "")
    end

    assert_equal %w[append append], broadcasts.map { |stream| stream["action"] }
    assert_includes broadcasts.first.to_html, "Question"
  end

  test "the monthly budget counts only spending on the app's keys this month" do
    with_budget(10) do
      record_usage(input_tokens: 1, total_cost: 6, created_at: 1.month.ago)
      record_usage(input_tokens: 1, total_cost: 9.5)
      assert_not @chat.over_budget?

      record_usage(input_tokens: 1, total_cost: 0.5)
      assert @chat.over_budget?

      users(:one).provider_keys.create!(provider: "openai", api_key: "sk-test-own")
      assert_not @chat.over_budget?, "the user's own key isn't the app's money"
    end
  end

  test "over budget, the reply is refused with a message instead of calling the model" do
    record_usage(input_tokens: 1, total_cost: 12)

    with_budget(10) do
      html = capture_turbo_stream_broadcasts(@chat) { @chat.respond("Hello") }.map(&:to_html).join
      assert_includes html, "Monthly limit reached"
    end
    assert_empty @chat.messages, "nothing was sent"
  end

  test "a failed reply shows the error in the chat" do
    @chat.define_singleton_method(:prepare) { raise RubyLLM::Error, "The model server is down" }

    html = capture_turbo_stream_broadcasts(@chat) { @chat.respond("Hello") }.map(&:to_html).join
    assert_includes html, "The model server is down"
  end

  test "a model that keeps calling tools is paused with a way to continue" do
    @chat.define_singleton_method(:ask) { |*| raise RubyLLM::ToolRoundLimitError, "Reached the tool round limit (10)" }

    html = capture_turbo_stream_broadcasts(@chat) { @chat.respond("Hello") }.map(&:to_html).join
    assert_includes html, "Paused after 10 tool rounds"
    assert_includes html, "continue"
  end

  test "a running code run shows its last lines of output, then clears them for its result" do
    @chat.send(:watch_code_runs)

    shown, cleared = capture_turbo_stream_broadcasts(@chat) do
      @chat.send(:show_code_output, "call_1", "total <42>")
      @chat.send(:clear_code_output)
    end.map(&:to_html)

    assert_includes shown, %(target="run_output_call_1")
    assert_includes shown, "total &lt;42&gt;"
    assert_includes cleared, %(target="run_output_call_1")
    assert_not_includes cleared, "total"
  end

  test "streaming keeps chunks that are only line breaks" do
    @chat.messages.create!(role: :assistant, content: "")

    [ "## Tips", "\n\n", "Body" ].each { |text| @chat.send(:stream, chunk(text)) }
    assert_equal "## Tips\n\nBody", @chat.instance_variable_get(:@streamed_text)
  end

  test "thinking streams into an open Thinking box until the answer starts" do
    reply = @chat.messages.create!(role: :assistant, content: "")

    html = capture_turbo_stream_broadcasts(@chat) { @chat.send(:stream, chunk(thinking: "Let me <b>see</b>")) }.sole.to_html
    assert_includes html, %(target="thinking_message_#{reply.id}")
    assert_includes html, "<details"
    assert_match(/<details[^>]* open/, html)
    assert_includes html, "Let me &lt;b&gt;see&lt;/b&gt;"

    @chat.instance_variable_set(:@streamed_at, nil) # past the throttle
    html = capture_turbo_stream_broadcasts(@chat) { @chat.send(:stream, chunk("Answer")) }.sole.to_html
    assert_includes html, %(target="content_message_#{reply.id}")
  end

  test "a finished reply keeps its thinking in a closed box, and replies without any show none" do
    reply = @chat.messages.create!(role: :assistant, content: "Done", thinking_text: "Because")
    html = ApplicationController.render(partial: "messages/assistant", locals: { assistant: reply })
    assert_match(/<details[^>]*>\s*<summary/, html)
    assert_no_match(/<details[^>]* open/, html)
    assert_includes html, "Because"

    reply.update!(thinking_text: nil)
    assert_match(/<details[^>]* hidden/, ApplicationController.render(partial: "messages/assistant", locals: { assistant: reply }))
  end

  test "prompt caching is asked for when config/llm.yml has it on" do
    assert_equal({}, @chat.prepare.to_llm.caching)

    with_llm_config(prompt_caching: false) { assert_nil Chat.find(@chat.id).prepare.to_llm.caching }
  end

  test "a streaming reply is shown as rendered markdown" do
    reply = @chat.messages.create!(role: :assistant, content: "")

    html = capture_turbo_stream_broadcasts(@chat) { reply.broadcast_content("**Hi** <script>x</script>") }.sole.to_html
    assert_includes html, %(target="content_message_#{reply.id}")
    assert_includes html, "<strong>Hi</strong>"
    assert_not_includes html, "<script>"
  end

  test "Code adds run_code: as it is in auto, behind approval in manual, never in plan" do
    with_code_execution_available do
      @chat.apply_settings(run_code: "1")
      assert_not registered_tools.fetch(:run_code).requires_approval?

      @chat.update!(mode: "manual")
      assert registered_tools.fetch(:run_code).requires_approval?

      @chat.update!(mode: "plan")
      assert_not registered_tools.key?(:run_code)

      @chat.update!(mode: "auto", run_code: false)
      assert_not registered_tools.key?(:run_code)
    end
  end

  test "Code adds nothing where the host can't start a sandbox" do
    with_code_execution_available(false) do
      @chat.update!(run_code: true)
      assert_not registered_tools.key?(:run_code)
    end
  end

  private

  def chunk(content = "", thinking: nil)
    RubyLLM::Chunk.new(role: :assistant, content:, thinking: (RubyLLM::Thinking.build(text: thinking) if thinking))
  end

  def with_llm_config(**settings)
    previous = Rails.configuration.x.llm.slice(*settings.keys)
    Rails.configuration.x.llm.merge!(settings)
    yield
  ensure
    Rails.configuration.x.llm.merge!(previous)
  end

  def with_code_execution_available(available = true)
    ApplicationSandbox.instance_variable_set(:@available, available)
    yield
  ensure
    ApplicationSandbox.remove_instance_variable(:@available)
  end

  def record_usage(**attributes)
    RubyLLM::ActiveRecord::Usage.create!(owner: users(:one), chat: @chat, operation: "chat",
      provider: "openai", model: "test-model", status: "succeeded", **attributes)
  end

  def with_budget(dollars)
    Rails.configuration.x.llm[:monthly_budget] = dollars
    yield
  ensure
    Rails.configuration.x.llm[:monthly_budget] = nil
  end

  # Stands in for the model: side_chat answers with whatever +reply+ returns.
  def with_side_chat(reply)
    fake = Object.new
    fake.define_singleton_method(:with_instructions) { |_| self }
    fake.define_singleton_method(:ask) { |text| Data.define(:content).new(reply.call(text)) }
    @chat.define_singleton_method(:side_chat) { fake }
    yield
  end

  def registered_tools
    @chat.prepare.to_llm.tools
  end

  def with_skills(skills)
    original = Skill.method(:where)
    Skill.define_singleton_method(:where) { |_slugs| skills }
    yield
  ensure
    Skill.define_singleton_method(:where, original)
  end
end
