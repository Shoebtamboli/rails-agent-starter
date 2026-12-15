require "test_helper"

class ChatControlsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai")
    @question = @chat.messages.create!(role: "user", content: "First question")
  end

  test "chats are addressed by a random id, not their number" do
    assert_no_match(/\/#{@chat.id}\z/, chat_path(@chat))
    get chat_path(@chat)
    assert_response :success
    get "/chats/#{@chat.id}"
    assert_response :not_found
  end

  test "a new chat shows Stop before its first reply begins, but not once that's unlikely" do
    post chats_path, params: { content: "Hi", model: "openai:test-model" }
    chat = users(:one).chats.order(:id).last

    get chat_path(chat)
    assert_select "#chat_status [data-responding]"
    assert_select "turbo-cable-stream-source[data-resync-stale-value=true]" # re-checks once it connects

    travel 11.seconds do
      get chat_path(chat)
      assert_select "#chat_status [data-responding]", count: 0
    end
  end

  test "renaming sets the title, and a blank name falls back to the first message" do
    patch chat_path(@chat), params: { chat: { title: "  \"Trip ideas\"  " } }
    assert_equal "Trip ideas", @chat.reload.title

    patch chat_path(@chat), params: { chat: { title: "" } }
    assert_nil @chat.reload.title
    get chat_path(@chat)
    assert_includes response.body, 'value="First question"'
  end

  test "the chat shows how full the context is and where messages were summarized" do
    reply = @chat.messages.create!(role: "assistant", content: "First answer")
    @chat.messages.create!(role: "user", content: "Second question")
    @chat.update!(context_summary: "They asked one question.", summarized_through_id: reply.id)
    RubyLLM::ActiveRecord::Usage.create!(owner: users(:one), chat: @chat, operation: "chat", provider: "openai",
      model: "test-model", status: "succeeded", input_tokens: 420)

    get chat_path(@chat)
    assert_select "#context_popover turbo-frame#context_breakdown[src=?][loading=lazy]", chat_context_path(@chat)
    assert_select "#chat_context button[aria-label^=?]", "Context: 420 of 1k tokens (42%)"
    assert_select "#context_divider + #message_#{reply.id + 1}"
    assert_select "#context_divider", text: /They asked one question/
  end

  test "the context ring shows before the first reply too" do
    get chat_path(@chat)
    assert_select "#chat_context button[aria-label^=?]", "Context: 0 of 1k tokens (0%)"

    get new_chat_path
    assert_select "#context_popover", text: /Context: empty/
    assert_select "#context_popover turbo-frame", count: 0
  end

  test "the context popover breaks down what the window holds, for the chat's owner only" do
    @chat.messages.create!(role: "assistant", content: "First answer")
    RubyLLM::ActiveRecord::Usage.create!(owner: users(:one), chat: @chat, operation: "chat", provider: "openai",
      model: "test-model", status: "succeeded", input_tokens: 300)

    get chat_context_path(@chat)
    assert_response :success
    assert_select "turbo-frame#context_breakdown", text: /30% used/
    assert_select "td", text: /Messages/
    assert_select "td", text: /Free space/

    sign_in_as users(:two)
    get chat_context_path(@chat)
    assert_response :not_found
  end

  test "approving a plan switches to auto and carries it out, once" do
    @chat.update!(mode: "plan")
    @chat.messages.create!(role: "assistant", content: "1. Look things up")

    assert_enqueued_with(job: ChatResponseJob, args: [ @chat, Chat::PLAN_APPROVED, [] ]) do
      post chat_plan_approval_path(@chat)
    end
    assert_equal "auto", @chat.reload.mode

    assert_no_enqueued_jobs { post chat_plan_approval_path(@chat) }
  end

  test "the chat page catches up after its live connection drops" do
    get chat_path(@chat)
    assert_select "turbo-cable-stream-source[data-controller=resync]"
  end

  test "Stop is offered while a reply is being written and records the request" do
    @chat.messages.create!(role: "assistant", content: "")
    assert @chat.responding?

    get chat_path(@chat)
    assert_select "#chat_status [data-responding]"
    assert_select "button[data-stop][formaction=?]", chat_cancellation_path(@chat)

    post chat_cancellation_path(@chat)
    assert_response :no_content
    assert @chat.reload.cancelled
  end

  test "regenerate replaces the last reply and keeps its usage" do
    reply = @chat.messages.create!(role: "assistant", content: "Old answer")
    usage = RubyLLM::ActiveRecord::Usage.create!(owner: users(:one), chat: @chat, message: reply,
                                                 operation: "chat", provider: "openai", model: "test-model", status: "succeeded")

    assert_enqueued_with(job: ChatResponseJob, args: [ @chat, nil, [] ]) do
      post chat_regeneration_path(@chat)
    end

    assert_equal [ @question.id ], @chat.messages.pluck(:id)
    assert RubyLLM::ActiveRecord::Usage.exists?(usage.id), "usage history survives regenerating"

    assert_no_enqueued_jobs { post chat_regeneration_path(@chat) } # a double click, before the new reply starts
  end

  test "sending flips the composer to Stop, and a second message waits for the reply" do
    assert_enqueued_jobs 1, only: ChatResponseJob do
      post chat_messages_path(@chat), params: { content: "Next question" }, as: :turbo_stream
    end
    assert_includes response.body, "data-responding"

    @chat.messages.create!(role: "assistant", content: "") # the reply is now being written
    assert_no_enqueued_jobs only: ChatResponseJob do
      post chat_messages_path(@chat), params: { content: "Impatient follow-up" }, as: :turbo_stream
    end
  end

  test "a chat with no reply in progress shows no Stop marker" do
    get chat_path(@chat)
    assert_select "#chat_status [data-responding]", count: 0
  end

  test "regenerate does nothing while a reply is still being written" do
    @chat.messages.create!(role: "assistant", content: "")

    assert_no_enqueued_jobs { post chat_regeneration_path(@chat) }
  end

  test "another user's chat can't be stopped, renamed or regenerated" do
    other = users(:two).chats.create!(model: "test-model", provider: "openai")

    post chat_cancellation_path(other)
    assert_response :not_found
    patch chat_path(other), params: { chat: { title: "mine now" } }
    assert_response :not_found
    post chat_regeneration_path(other)
    assert_response :not_found
  end
end
