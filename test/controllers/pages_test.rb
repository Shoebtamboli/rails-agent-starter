require "test_helper"

class PagesTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "every page renders" do
    chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)

    [ new_chat_path, chats_path, chat_path(chat), account_path, usage_path, connectors_path, new_connector_path, connectors_directory_path, skills_path, models_path, memories_path ].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "connectors can be added and their token stays secret" do
    post connectors_path, params: { connector: { name: "Docs", url: "https://example.com/mcp", auth_token: "tok", enabled: "1" } }
    assert_redirected_to connectors_path

    get edit_connector_path(Connector.last)
    assert_not_includes response.body, "tok\""
  end

  test "connectors can be switched off and on from the list, keeping their token" do
    connector = users(:one).connectors.create!(name: "Docs", url: "https://example.com/mcp", auth_token: "tok")

    get connectors_path
    assert_select "button[role=switch][aria-checked=true]"

    patch connector_path(connector), params: { connector: { enabled: false } }
    assert_redirected_to connectors_path
    assert_not connector.reload.enabled?
    assert_equal "tok", connector.auth_token

    get connectors_path
    assert_select "button[role=switch][aria-checked=false]"
  end

  test "adding a server from the directory returns to the directory and marks it added" do
    server = Rails.configuration.x.connector_directory[:servers].first

    post connectors_path, params: { connector: server.slice(:name, :url), return_to: "directory" }
    assert_redirected_to connectors_directory_path

    follow_redirect!
    assert_select "li", text: /#{Regexp.escape(server[:name])}.*Added/m
  end

  test "adding a sign-in server from the directory goes straight to its Sign in button" do
    server = Rails.configuration.x.connector_directory[:servers].find { |entry| entry[:name] == "Notion" }

    get connectors_directory_path
    assert_select "li", text: /Notion\s+Sign in/

    post connectors_path, params: { connector: server.slice(:name, :url), return_to: "directory" }
    assert_redirected_to connectors_path
    assert users(:one).connectors.find_by!(url: server[:url]).needs_sign_in?

    follow_redirect!
    assert_select "button", text: "Sign in"
    assert_select "#flash", text: /Added Notion\. Sign in to use it\./
  end

  test "adding GitHub from the directory opens a filled-in form that asks for a token" do
    get connectors_directory_path
    assert_select "li", text: /GitHub\s+Token/
    assert_select "a[href=?]", new_connector_path(connector: { name: "GitHub", url: "https://api.githubcopilot.com/mcp/" }), text: "Add"

    get new_connector_path(connector: { name: "GitHub", url: "https://api.githubcopilot.com/mcp/" })
    assert_select "input[name='connector[name]'][value=GitHub]"
    assert_select "input[name='connector[auth_token]'][required]"
    assert_select "a[href=?]", "https://github.com/settings/personal-access-tokens/new"

    post connectors_path, params: { connector: { name: "GitHub", url: "https://api.githubcopilot.com/mcp/", auth_token: "github_pat_test" } }
    connector = users(:one).connectors.find_by!(name: "GitHub")
    assert_equal "github_pat_test", connector.auth_token
    assert_not connector.needs_sign_in?
  end

  test "sending a message queues the reply without calling a model" do
    chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)

    assert_enqueued_with(job: ChatResponseJob) do
      post chat_messages_path(chat), params: { content: "hi", mode: "plan", skill_names: [ "", "concise" ] }, as: :turbo_stream
    end
    assert_equal "plan", chat.reload.mode
    assert_equal [ "concise" ], chat.skill_names
  end

  test "starter prompts show on a new chat, not inside a conversation" do
    get new_chat_path
    assert_includes response.body, "Plan a three-day trip"

    chat = users(:one).chats.create!(model: "test-model", provider: "openai")
    get chat_path(chat)
    assert_not_includes response.body, "Plan a three-day trip"
  end
end
