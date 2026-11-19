require "test_helper"

class UsagesTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @chat = @user.chats.create!(model: "test-model", provider: "openai")
    record(@user, chat: @chat, input_tokens: 1200, output_tokens: 300, total_cost: 0.0042)
    record(@user, chat: @chat, input_tokens: 800, output_tokens: 200, total_cost: nil) # e.g. your own endpoint
    record(users(:two), input_tokens: 99_999, output_tokens: 1)
    sign_in_as @user
  end

  test "shows only the signed-in user's usage" do
    get usage_path

    assert_response :success
    assert_select "dd", text: "2"          # requests
    assert_select "dd", text: "2k"         # input tokens
    assert_select "dd", text: "$0.0042"    # unknown prices aren't counted as $0
    assert_not_includes response.body, "100k"
  end

  test "shows this month's spending against the budget" do
    get usage_path
    assert_not_includes response.body, "This month on the app's API keys", "no budget, no bar"

    Rails.configuration.x.llm[:monthly_budget] = 10
    get usage_path
    assert_includes response.body, "$0.00 of $10.00"
  ensure
    Rails.configuration.x.llm[:monthly_budget] = nil
  end

  test "usage outlives a deleted chat and its messages" do
    record(@user, chat: @chat, message: @chat.messages.create!(role: "assistant", content: "Hi"), input_tokens: 10)
    @chat.destroy!

    report = UsageReport.new(@user.ruby_llm_usages).totals
    assert_equal 3, report[:requests]

    get usage_path
    assert_includes response.body, "Other (titles, deleted chats)"
  end

  private

  test "code runs are counted in seconds, apart from model requests" do
    2.times do
      RubyLLM::ActiveRecord::Usage.create!(owner: @user, chat: @chat, operation: "code_execution", provider: "sandbox",
        model: "ApplicationSandbox", status: "succeeded", server_tool_use: { "code_execution_seconds" => 1.25 })
    end

    get usage_path

    assert_select "dd", text: "2" # still two model requests
    assert_includes response.body, "Code runs: <span class=\"tabular-nums\">2</span>"
    assert_includes response.body, "2.5</span> seconds"
    assert_not_includes response.body, "ApplicationSandbox"
  end

  def record(user, chat: nil, **tokens)
    RubyLLM::ActiveRecord::Usage.create!(owner: user, chat:, operation: "chat", provider: "openai", model: "test-model", status: "succeeded", **tokens)
  end
end
