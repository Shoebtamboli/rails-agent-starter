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

  test "a 401 means sign-in is needed, unless a bearer token is set, and listing tools clears it" do
    connector = users(:one).connectors.create!(name: "Linear", url: "https://mcp.example.com/mcp")
    stub_tools(connector) { raise RubyLLM::UnauthorizedError, "requires authorization" }

    assert_raises(RubyLLM::UnauthorizedError) { connector.refresh_tools }
    assert connector.reload.needs_sign_in?

    stub_tools(connector) { [] }
    connector.refresh_tools
    assert_not connector.reload.needs_sign_in?

    connector.update!(auth_token: "wrong")
    stub_tools(connector) { raise RubyLLM::UnauthorizedError, "bad token" }
    assert_raises(RubyLLM::UnauthorizedError) { connector.refresh_tools }
    assert_not connector.reload.needs_sign_in?
  end

  test "directory servers marked sign_in start out needing sign-in, unless a token is set" do
    assert users(:one).connectors.create!(name: "Linear", url: "https://mcp.linear.app/mcp").needs_sign_in?
    assert_not users(:two).connectors.create!(name: "Linear", url: "https://mcp.linear.app/mcp", auth_token: "lin_api_x").needs_sign_in?
    assert_not users(:one).connectors.create!(name: "Docs", url: "https://learn.microsoft.com/api/mcp").needs_sign_in?
  end

  test "every directory entry is a complete https server" do
    Rails.configuration.x.connector_directory[:servers].each do |server|
      assert server.values_at(:name, :url, :category, :description).all?(&:present?), server[:name]
      assert server[:url].start_with?("https://"), server[:name]
    end
  end

  test "removing the last connector for a server deletes the user's sign-in for it" do
    url = "https://mcp.example.com/mcp"
    connector = users(:one).connectors.create!(name: "Linear", url:)
    RubyLLM::ActiveRecord::MCPCredential.write("#{users(:one).to_gid}@#{url}", { "access_token" => "token" }, owner: users(:one))
    signed_in = -> { RubyLLM.mcp(url:, oauth: { owner: users(:one) }).authorized? }

    users(:one).connectors.create!(name: "Linear again", url:).destroy!
    assert signed_in.call

    connector.destroy!
    assert_not signed_in.call
  end

  test "changing a connector's URL deletes the user's sign-in for the old server" do
    old_url = "https://old.example.com/mcp"
    connector = users(:one).connectors.create!(name: "Linear", url: old_url)
    RubyLLM::ActiveRecord::MCPCredential.write("#{users(:one).to_gid}@#{old_url}", { "access_token" => "token" }, owner: users(:one))

    connector.update!(url: "https://new.example.com/mcp")
    assert_not RubyLLM.mcp(url: old_url, oauth: { owner: users(:one) }).authorized?
  end

  test "in production, connectors must be public https servers" do
    with_private_connectors(false) do
      assert users(:one).connectors.new(name: "a", url: "https://1.1.1.1/mcp").valid?

      %w[http://1.1.1.1/mcp https://localhost/mcp https://127.0.0.1/mcp https://10.0.0.5/mcp https://192.168.1.20/mcp
         https://169.254.169.254/latest https://[::1]/mcp https://[::ffff:127.0.0.1]/mcp https://0.0.0.0/mcp].each do |url|
        assert_not users(:one).connectors.new(name: "b", url:).valid?, url
      end
    end
  end

  test "a connector whose address turned private is refused before connecting" do
    connector = users(:one).connectors.create!(name: "Docs", url: "https://10.0.0.5/mcp")

    with_private_connectors(false) do
      assert_raises(ArgumentError) { connector.mcp }
    end
  end

  private

  def stub_tools(connector, &tools)
    server = Object.new
    server.define_singleton_method(:tools, &tools)
    connector.define_singleton_method(:mcp) { server }
  end

  def with_private_connectors(allowed)
    original = Rails.configuration.x.allow_private_connectors
    Rails.configuration.x.allow_private_connectors = allowed
    yield
  ensure
    Rails.configuration.x.allow_private_connectors = original
  end
end
