require "test_helper"

class ConnectorTest < ActiveSupport::TestCase
  test "accepts http and https URLs only" do
    assert users(:one).connectors.new(name: "a", url: "https://mcp.example.com/mcp").valid?
    assert users(:one).connectors.new(name: "b", url: "http://localhost:3000/mcp").valid?

    [ "ftp://example.com", "javascript:alert(1)", "https://ok.example\nhttp://evil", "not a url" ].each do |url|
      assert_not users(:one).connectors.new(name: "c", url:).valid?, url.inspect
    end
  end
end
