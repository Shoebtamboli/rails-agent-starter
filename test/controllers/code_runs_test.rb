require "test_helper"

# Rows as RubyLLM saves a run_code call and its result, so no sandbox or model is needed.
class CodeRunsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
    @chat.messages.create!(role: "user", content: "Count to 42")
    assistant = @chat.messages.create!(role: "assistant", content: "")
    @tool_call = RubyLLM::ActiveRecord::ToolCall.create!(
      message: assistant, tool_call_id: "call_1", name: "run_code", arguments: { language: "ruby", code: "puts 6 * 7" }
    )
  end

  test "a run shows its code, output and the files it returned" do
    result = @chat.messages.create!(role: "tool", content: { exit_code: 0, stdout: "42\n", stderr: "", files: %w[chart.png chart.svg] }.to_json)
    result.attachments.attach(io: StringIO.new("png"), filename: "chart.png", content_type: "image/png", identify: false)
    result.attachments.attach(io: StringIO.new("<svg/>"), filename: "chart.svg", content_type: "image/svg+xml", identify: false)
    @tool_call.update!(result:)

    get chat_path(@chat)

    assert_select "#message_tool_call_call_1 pre", text: "puts 6 * 7"
    assert_includes response.body, "exit 0"
    assert_select "img[alt=?]", "chart.png"
    assert_select "img[alt=?]", "chart.svg", count: 0
    assert_select "a", text: "chart.svg"
  end

  test "manual mode shows the code on the approval card" do
    @chat.update!(mode: "manual")
    @tool_call.update!(approval: "pending")

    get chat_path(@chat)

    assert_select "#chat_status pre", text: "puts 6 * 7"
  end
end
