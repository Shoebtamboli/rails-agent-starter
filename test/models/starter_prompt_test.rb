require "test_helper"

class StarterPromptTest < ActiveSupport::TestCase
  test "new accounts get the starter connectors" do
    user = User.create!(email_address: "fresh@example.com", password: "long enough pw")
    assert_equal [ "Microsoft Learn" ], user.connectors.pluck(:name)
  end

  test "suggestions needing a missing connector are hidden" do
    user = users(:one)
    assert_not_includes StarterPrompt.for(user).map(&:title), "Ask the Microsoft docs"

    connector = user.connectors.create!(name: "Microsoft Learn", url: "https://learn.microsoft.com/api/mcp")
    suggestion = StarterPrompt.for(user).find { |prompt| prompt.title == "Ask the Microsoft docs" }
    assert_equal [ connector.id ], suggestion.connector_ids
  end

  test "suggestions carry their skills, mode and attachment flag" do
    prompts = StarterPrompt.for(users(:one)).index_by(&:title)

    assert_equal [ "timekeeper" ], prompts["What time is it in Tokyo?"].skills
    assert_equal "plan", prompts["Plan a three-day trip"].mode
    assert_equal "auto", prompts["Summarize a file"].mode
    assert prompts["Summarize a file"].attach
  end
end
