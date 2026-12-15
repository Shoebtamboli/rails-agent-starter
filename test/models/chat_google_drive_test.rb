require "test_helper"
require_relative "../test_helpers/google_test_helper"

class ChatGoogleDriveTest < ActiveSupport::TestCase
  include GoogleTestHelper

  setup do
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
    connected_google_account
  end

  test "Google Drive is switched on from the Connectors menu's values" do
    @chat.apply_settings(connector_ids: [ "", Chat::GOOGLE_DRIVE ])
    assert @chat.google_drive?
    assert_empty @chat.connector_ids

    @chat.apply_settings(connector_ids: [ "" ])
    assert_not @chat.google_drive?
  end

  test "its tools run as-is in auto, behind approval in manual, and stay in plan, being read-only" do
    assert_not drive_tools.any?, "off until the chat switches it on"

    @chat.update!(google_drive: true)
    assert_equal %i[google_drive_read google_drive_search], drive_tools.keys.sort
    assert drive_tools.values.none?(&:requires_approval?)

    @chat.update!(mode: "manual")
    assert drive_tools.values.all?(&:requires_approval?)

    @chat.update!(mode: "plan")
    assert_equal 2, drive_tools.size
  end

  test "no tools without a connected account, and they reach only this chat's user's Drive" do
    @chat.update!(google_drive: true)
    @google_stubs.get("https://www.googleapis.com/drive/v3/files") do |env|
      assert_equal "Bearer ya29.access", env.request_headers["Authorization"]
      json(files: [])
    end
    assert_equal({ files: [] }, Chat.find(@chat.id).prepare.to_llm.tools[:google_drive_search].execute(query: "x"))

    users(:one).google_account.destroy!
    assert_empty drive_tools
  end

  private

  def drive_tools
    Chat.find(@chat.id).prepare.to_llm.tools.select { |name, _| name.to_s.start_with?("google_drive") }
  end
end
