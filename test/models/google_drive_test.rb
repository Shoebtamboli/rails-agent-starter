require "test_helper"
require_relative "../test_helpers/google_test_helper"

class GoogleDriveTest < ActiveSupport::TestCase
  include GoogleTestHelper

  setup { @drive = connected_google_account.drive }

  test "search looks in names and contents, with quotes escaped, using the user's token" do
    @google_stubs.get("https://www.googleapis.com/drive/v3/files") do |env|
      assert_equal "Bearer ya29.access", env.request_headers["Authorization"]
      assert_equal "fullText contains 'Dana\\'s budget' and trashed = false", env.params["q"]
      json(files: [ { id: "f1", name: "Budget", mimeType: "application/vnd.google-apps.spreadsheet" } ])
    end

    assert_equal "f1", @drive.search("Dana's budget")[:files].sole["id"]
  end

  test "a Google Doc is read as text, cut to the limit" do
    @google_stubs.get("https://www.googleapis.com/drive/v3/files/doc1") { json(id: "doc1", name: "Notes", mimeType: "application/vnd.google-apps.document", webViewLink: "https://docs.google.com/d/doc1") }
    @google_stubs.get("https://www.googleapis.com/drive/v3/files/doc1/export") do |env|
      assert_equal "text/plain", env.params["mimeType"]
      [ 200, {}, "x" * (GoogleDrive::MAX_CHARACTERS + 10) ]
    end

    result = @drive.read("doc1")
    assert_equal [ "Notes", true, GoogleDrive::MAX_CHARACTERS ], [ result[:name], result[:truncated], result[:text].size ]
  end

  test "files that aren't text, and Google errors, come back as errors the model can explain" do
    @google_stubs.get("https://www.googleapis.com/drive/v3/files/pic") { json(id: "pic", name: "Photo", mimeType: "image/png", webViewLink: "https://drive.google.com/pic") }
    @google_stubs.get("https://www.googleapis.com/drive/v3/files/gone") { json({ error: { message: "File not found: gone." } }, status: 404) }

    assert_match(/can't read as text/, @drive.read("pic")[:error])
    assert_match(/404: File not found/, @drive.read("gone")[:error])
  end
end
