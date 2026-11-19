require "test_helper"

class ApprovalsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
    @chat.update!(mode: "manual", skill_names: [ "timekeeper" ])
    @chat.messages.create!(role: "user", content: "What time is it in Tokyo?")
    assistant = @chat.messages.create!(role: "assistant", content: "")
    # RubyLLM saves a call that needs approval as pending.
    @tool_call = RubyLLM::ActiveRecord::ToolCall.create!(
      message: assistant, tool_call_id: "call_1", name: "current_time", arguments: { timezone: "Asia/Tokyo" }, approval: "pending"
    )
  end

  test "a manual-mode chat paused on a tool call shows an approval card" do
    assert @chat.paused_on_tools?

    get chat_path(@chat)
    assert_response :success
    assert_includes response.body, "Waiting for your approval"
    assert_includes response.body, "Asia/Tokyo"
  end

  test "approving records the decision and resumes the chat, once" do
    assert_enqueued_with(job: ChatResponseJob, args: [ @chat, nil, [] ]) do
      patch chat_approval_path(@chat, "call_1"), params: { decision: "approve" }
    end

    assert_equal "approved", @tool_call.reload.approval
    assert_empty Chat.find(@chat.id).open_approvals

    assert_no_enqueued_jobs { patch chat_approval_path(@chat, "call_1"), params: { decision: "approve" } }
    assert_response :not_found
  end

  test "denying records the decision and resumes the chat" do
    assert_enqueued_with(job: ChatResponseJob) do
      patch chat_approval_path(@chat, "call_1"), params: { decision: "deny" }
    end

    assert_equal "denied", @tool_call.reload.approval
    assert_empty Chat.find(@chat.id).open_approvals
  end

  test "an unknown tool call is not found" do
    patch chat_approval_path(@chat, "call_missing"), params: { decision: "approve" }
    assert_response :not_found
  end

  test "auto mode does not ask for approval" do
    @chat.update!(mode: "auto")
    @tool_call.update!(approval: nil) # how RubyLLM saves a call that needs no approval

    get chat_path(@chat)
    assert_not_includes response.body, "Waiting for your approval"
  end
end
