require "test_helper"

class ConnectorTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "accepts http and https URLs only" do
    assert users(:one).connectors.new(name: "a", url: "https://mcp.example.com/mcp").valid?
    assert users(:one).connectors.new(name: "b", url: "http://localhost:3000/mcp").valid?

    [ "ftp://example.com", "javascript:alert(1)", "https://ok.example\nhttp://evil", "not a url" ].each do |url|
      assert_not users(:one).connectors.new(name: "c", url:).valid?, url.inspect
    end
  end

  test "tools are listed again in the background when the URL or token changes" do
    connector = nil
    assert_enqueued_with(job: ConnectorToolsJob) do
      connector = users(:one).connectors.create!(name: "Docs", url: "https://mcp.example.com/mcp")
    end

    assert_no_enqueued_jobs(only: ConnectorToolsJob) { connector.update!(enabled: false) }
    assert_enqueued_with(job: ConnectorToolsJob) { connector.update!(auth_token: "secret") }
  end

  test "tool names are saved without the connector prefix" do
    connector = users(:one).connectors.create!(name: "Microsoft Learn", url: "https://mcp.example.com/mcp")
    tools = %w[microsoft_learn_docs_search microsoft_learn_docs_fetch].map { |name| Data.define(:name).new(name) }
    connector.define_singleton_method(:mcp) { Data.define(:tools).new(tools) }

    connector.refresh_tools
    assert_equal %w[docs_search docs_fetch], connector.reload.tool_names
  end
end
