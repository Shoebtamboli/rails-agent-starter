# Reads one file from the chat user's Google Drive as text: Docs and Slides as plain text, Sheets
# as CSV, and text files as they are. Built per chat like GoogleDriveSearch.
class GoogleDriveRead < ApplicationTool
  description "Reads a file from the user's Google Drive as text, by the id google_drive_search returned. " \
              "Long files are cut to the first #{GoogleDrive::MAX_CHARACTERS} characters."
  parameter :file_id, description: "The file's id from google_drive_search"
  read_only

  def initialize(account)
    @account = account
    super()
  end

  def execute(file_id:)
    @account.drive.read(file_id)
  end
end
