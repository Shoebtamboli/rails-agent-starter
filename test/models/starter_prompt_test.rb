require "test_helper"

class StarterPromptTest < ActiveSupport::TestCase
  test "new accounts get the starter connectors" do
    user = User.create!(email_address: "fresh@example.com", password: "long enough pw")
    assert_equal Rails.application.config_for(:starter)[:connectors].pluck(:name), user.connectors.order(:id).pluck(:name)
  end

  test "the code suggestion shows only where code can run, and switches Code on" do
    ApplicationSandbox.instance_variable_set(:@available, false)
    assert_not_includes StarterPrompt.for(users(:one)).map(&:title), "Count Friday the 13ths"

    ApplicationSandbox.instance_variable_set(:@available, true)
    assert StarterPrompt.for(users(:one)).find { |prompt| prompt.title == "Count Friday the 13ths" }.run_code
  ensure
    ApplicationSandbox.remove_instance_variable(:@available)
  end

  test "suggestions needing a missing connector are hidden" do
    user = users(:one)
    assert_not_includes StarterPrompt.for(user).map(&:title), "Ask the Microsoft docs"

    connector = user.connectors.create!(name: "Microsoft Learn", url: "https://learn.microsoft.com/api/mcp")
    suggestion = StarterPrompt.for(user).find { |prompt| prompt.title == "Ask the Microsoft docs" }
    assert_equal [ connector.id ], suggestion.connector_ids
  end

  test "suggestions carry their mode and attachment flag" do
    prompts = StarterPrompt.for(users(:one)).index_by(&:title)

    assert_equal "plan", prompts["Plan a three-day trip"].mode
    assert_equal "auto", prompts["Summarize a file"].mode
    assert prompts["Summarize a file"].attach
  end
end
