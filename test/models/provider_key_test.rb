require "test_helper"

class ProviderKeyTest < ActiveSupport::TestCase
  test "keys are stripped, encrypted at rest and masked for display" do
    key = users(:one).provider_keys.create!(provider: "anthropic", api_key: " sk-ant-secret-1234\n")
    raw = ProviderKey.connection.select_value("SELECT api_key FROM provider_keys WHERE id = #{key.id}")

    assert_not_includes raw, "secret"
    assert_equal "••••1234", key.masked_key
  end

  test "only known providers, one key each per user" do
    assert_not users(:one).provider_keys.new(provider: "nope", api_key: "x").valid?

    users(:one).provider_keys.create!(provider: "openai", api_key: "a")
    assert_not users(:one).provider_keys.new(provider: "openai", api_key: "b").valid?
    assert users(:two).provider_keys.new(provider: "openai", api_key: "b").valid?
  end
end
